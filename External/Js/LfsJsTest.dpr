{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

program LfsJsTest;

// Tests of LfsJs (TLfsJs and LfsJs.dll): run, call, host functions, errors with their line,
// a host exception thrown in the script, an endless loop stopped, NaN and Infinity, a call back
// into the engine from a host function, globals kept, objects and arrays as JSON both ways, JSON and numbers as
// text, the database (TLfsDatabase, LfsSqlite.dll) through host functions as a script has it and from Delphi
// as a program has it, a script formatted. Prints PASS / FAIL per test; the exit code is the number of failures.
// Built with LfsJs.dll and LfsSqlite.dll beside it: dcc32 -U..\..\Source -E<their folder> LfsJsTest.dpr

{$APPTYPE CONSOLE}
{$WARN SYMBOL_PLATFORM OFF}

uses
  Windows, SysUtils, Classes, Variants, LfsTypes, LfsJs, LfsJsFormat, LfsSqlite,
  LfsTestChecks in '..\..\Tests\LfsTestChecks.pas';

type
  THost = class
    Engine: TLfsJs;
    Db: TLfsDatabase;
    Logged: string;
    procedure Host(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant);
  end;

const
  HostLog = 1;
  HostTwice = 2;
  HostFail = 3;
  HostAdd = 4; // calls the script's add back
  HostJson = 5; // its text as JSON
  HostEcho = 6; // its argument as it came
  HostQuery = 7; // Db's rows
  HostExec = 8;
  HostExact = 9; // its argument exactly: the switch of a code page kept

procedure THost.Host(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant);
var
  V: Variant;
  Rest: array of Variant;
  i: Integer;
begin
  SetLength(Rest, 0);
  if Id in [HostQuery, HostExec] then
    begin
      SetLength(Rest, Length(Args) - 1);
      for i := 1 to High(Args) do
        if VarIsStr(Args[i]) then Rest[i - 1] := Engine.HostText(i) else Rest[i - 1] := Args[i];
    end;
  case Id of
    HostJson: Value := LfsJsJson(LfsTextToUtf8(VarToStr(Args[0])));
    HostEcho: Value := Args[0];
    HostExact: Value := Engine.HostText(0);
    HostQuery: Value := LfsJsJson(Db.QueryJson(Engine.HostText(0), Rest, [doRestricted]));
    HostExec: Value := Db.Exec(Engine.HostText(0), Rest, [doRestricted]);
    HostLog: Logged := Logged + VarToStr(Args[0]) + ';';
    HostTwice: Value := Args[0] * 2;
    HostFail: raise Exception.Create('the host refused');
    HostAdd:
      if Engine.Call('add', [Args[0], Args[1]], V) then Value := V else raise Exception.Create(Engine.Error);
  end;
end;

type
  // The debugger's tests: each pause noted ('reason:line'), what is seen at some, and the commands
  // given one after the other (then Continue)
  TDebug = class
    Engine: TLfsJs;
    Stops: string;
    Commands: array of TLfsJsCommand;
    Next: Integer;
    Seen: string;
    SleepMs: Integer;
    procedure Pause(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer; const Text: string;
      var Command: TLfsJsCommand);
    procedure Expect(const Cmds: array of TLfsJsCommand);
  end;

const
  ReasonNames: array[TLfsJsPauseReason] of string = ('bp', 'step', 'debugger', 'error', 'request');

procedure TDebug.Expect(const Cmds: array of TLfsJsCommand);
var
  i: Integer;
begin
  SetLength(Commands, Length(Cmds));
  for i := 0 to High(Cmds) do
    Commands[i] := Cmds[i];
  Next := 0;
  Stops := '';
  Seen := '';
end;

procedure TDebug.Pause(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer; const Text: string;
  var Command: TLfsJsCommand);
var
  Items: TStringList;
  Value: string;
  i: Integer;
begin
  Stops := Stops + Format('%s:%d ', [ReasonNames[Reason], Line]);
  if Reason = prError then
    begin
      Seen := Seen + 'error=' + Text + ';';
      // An evaluation failing here leaves the error thrown as it is
      Engine.Evaluate(0, 'nothing.here', Value);
    end;
  // What a pause in add (line 3) shows: the stack, the arguments, an evaluation with them
  if (Line = 3) and (Seen = '') then
    begin
      Seen := Format('frames=%d;', [Engine.FrameCount]);
      for i := 0 to Engine.FrameCount - 1 do
        Seen := Seen + Format('%s@%d;', [Engine.FrameName(i), Engine.FrameLine(i)]);
      Items := TStringList.Create;
      try
        Engine.GetVariables(0, Items);
        Seen := Seen + 'vars=' + StringReplace(Items.Text, #13#10, ',', [rfReplaceAll]) + ';';
        Engine.GetGlobals(Items);
        Seen := Seen + 'globals=' + StringReplace(Items.Text, #13#10, ',', [rfReplaceAll]) + ';';
        // Members: a string's (its wrapper's own and String.prototype's), a number's
        Engine.GetMembers(0, 'label', Items);
        Seen := Seen + Format('members=%d,%d,', [Ord(Items.IndexOf('length') >= 0), Ord(Items.IndexOf('toUpperCase') >= 0)]);
        Engine.GetMembers(0, 'a', Items);
        Seen := Seen + Format('%d,%d;', [Ord(Items.IndexOf('toFixed') >= 0), Ord(not Engine.GetMembers(0, 'nothing.here', Items))]);
      finally
        Items.Free;
      end;
      Engine.Evaluate(0, 'a + b * 10', Value);
      Seen := Seen + 'eval=' + Value + ';';
      Engine.Evaluate(0, 'nothing.here', Value);
      Seen := Seen + 'evalerror=' + Value + ';';
    end;
  if SleepMs > 0 then Sleep(SleepMs);
  if Next <= High(Commands) then
    begin
      Command := Commands[Next];
      Inc(Next);
    end;
end;

const
  DebugScript =
    'var total = 0;'#10 +                                   // 1
    'function add(a, b) {'#10 +                             // 2
    '  var s = a + b;'#10 +                                 // 3
    '  total += s;'#10 +                                    // 4
    '  return s;'#10 +                                      // 5
    '}'#10 +                                                // 6
    'function run() {'#10 +                                 // 7
    '  var x = add(1, 2);'#10 +                             // 8
    '  var y = add(x, 4);'#10 +                             // 9
    '  debugger;'#10 +                                      // 10
    '  return y;'#10 +                                      // 11
    '}'#10 +                                                // 12
    'function fail() { var o = null; return o.x; }'#10 +    // 13
    'function slow() { var i = 0; while (true) { i++; } }'#10 + // 14
    'const label = "lfs";'#10 +                           // 15
    'function raise() { throw new Error("raised"); }'#10 +  // 16
    'function outer() { return raise() + 1; }'#10 +          // 17
    'function guarded() { try { debugger; return 1; } catch (e) { return 2; } }'#10 + // 18
    'function late(n) {'#10 +                               // 19
    '  if (n > 0) throw new Error("late");'#10 +            // 20
    '  return n;'#10 +                                      // 21
    '}'#10 +                                                // 22
    'function fresh(n) {'#10 +                              // 23
    '  const twice = n * 2;'#10 +                           // 24
    '  let more = twice + 1;'#10 +                          // 25
    '  return more;'#10 +                                   // 26
    '}'#10 +                                                // 27
    'function hoists(n) {'#10 +                             // 28
    '  return inner(n);'#10 +                               // 29
    '  function inner(m) { return m + 1; }'#10 +            // 30
    '}'#10 +                                                // 31
    'function calls() {'#10 +                               // 32
    '  var a = fresh(1);'#10 +                              // 33
    '  return a + hoists(1);'#10 +                          // 34
    '}'#10 +                                                // 35
    'function short(n) { const m = n; return m; }'#10 +     // 36
    'function plain(n) {'#10 +                              // 37
    '  const a = 5;'#10 +                                   // 38
    '  let f = () => a,'#10 +                               // 39
    '    g = 1;'#10 +                                       // 40
    '  const { x } = { x: 2 };'#10 +                        // 41
    '  var c;'#10 +                                         // 42
    '  function inside() { return 0; }'#10 +                // 43
    '  for (;;) {'#10 +                                     // 44
    '    if (n) break;'#10 +                                // 45
    '  }'#10 +                                              // 46
    '  if (!n) return false;'#10 +                          // 47
    '  c = true;'#10 +                                      // 48
    '  return c;'#10 +                                      // 49
    '}'#10;                                                 // 50
  // Settings as a script begins with
  SettingsScript =
    'const SPEED = 2,'#10 +                                 // 1
    '  HARD = 5; // m/s'#10 +                               // 2
    '// a comment'#10 +                                     // 3
    'const NAMES = {'#10 +                                  // 4
    '  one: 1,'#10 +                                        // 5
    '};'#10 +                                               // 6
    'let count = 0;'#10;                                    // 7

procedure DebuggerTests;
var
  D: TDebug;
  V: Variant;
  Ok: boolean;
  Started: Cardinal;
begin
  D := TDebug.Create;
  D.Engine := TLfsJs.Create(64 shl 20, 300);
  try
    D.Engine.OnPause := D.Pause;
    Check('debug script runs', D.Engine.Run(DebugScript), D.Engine.Error);
    D.Engine.StartDebugging;

    // Breakpoint in add: it stops at each call, sees the stack and the values; then 'debugger;'
    D.Engine.SetBreakpoints([3]);
    D.Expect([]);
    Ok := D.Engine.Call('run', [], V);
    Check('breakpoints and debugger statement', Ok and (V = 7) and (D.Stops = 'bp:3 bp:3 debugger:10 '),
      D.Stops + ' / ' + D.Engine.Error);
    Check('call stack at a breakpoint', Pos('frames=2;add@3;run@8;', D.Seen) = 1, D.Seen);
    Check('variables at a breakpoint', Pos('vars=a=1,b=2,s=undefined,;', D.Seen) > 0, D.Seen);
    Check('globals at a breakpoint (the script''s only)', Pos('globals=label="lfs",total=0,;', D.Seen) > 0, D.Seen);
    Check('evaluate with the frame''s variables', Pos('eval=21;', D.Seen) > 0, D.Seen);
    Check('members of a value in a frame', Pos('members=1,1,1,1;', D.Seen) > 0, D.Seen);
    Check('evaluate an error', Pos('evalerror=ReferenceError', D.Seen) > 0, D.Seen);

    // Stepping from a breakpoint on line 8: over to 9, into add (3), out back to run's next line
    D.Engine.SetBreakpoints([8]);
    D.Expect([jcStepOver, jcStepInto, jcStepOut]);
    Ok := D.Engine.Call('run', [], V);
    Check('step over, into, out', Ok and (D.Stops = 'bp:8 step:9 step:3 step:10 '), D.Stops + ' / ' + D.Engine.Error);

    // Into a function with const and let, and one with a function declared in it: their first line, not their head
    D.Engine.SetBreakpoints([33]);
    D.Expect([jcStepInto, jcStepOver, jcStepOut, jcStepInto, jcStepOver]);
    Ok := D.Engine.Call('calls', [], V);
    Check('step into a function with const and let', Ok and (Pos('bp:33 step:24 step:25 step:34 ', D.Stops) = 1),
      D.Stops + ' / ' + D.Engine.Error);
    Check('step into a function with one in it', Pos(' step:34 step:29 ', D.Stops) > 0, D.Stops);
    D.Engine.SetBreakpoints([]);
    D.Expect([]);
    D.Engine.RequestPause;
    Ok := D.Engine.Call('fresh', [1], V);
    Check('pause requested before const', Ok and (D.Stops = 'request:24 '), D.Stops);
    D.Expect([]);
    D.Engine.RequestPause;
    Ok := D.Engine.Call('short', [1], V);
    Check('a function on one line has its own', Ok and (D.Stops = 'request:36 '), D.Stops);
    // A breakpoint on the head of a function stops there, once a call
    D.Engine.SetBreakpoints([23]);
    D.Expect([jcStepOver]);
    Ok := D.Engine.Call('fresh', [1], V);
    Check('a breakpoint on a function''s head', Ok and (D.Stops = 'bp:23 step:24 '), D.Stops);

    // Every statement has a line to stop at, also one that only sets a value
    D.Engine.SetBreakpoints([38, 39, 40, 41, 45, 47, 48, 49]);
    D.Expect([]);
    Ok := D.Engine.Call('plain', [1], V);
    Check('breakpoints on plain statements', Ok and (V = true) and
      (D.Stops = 'bp:38 bp:39 bp:40 bp:41 bp:45 bp:47 bp:48 bp:49 '), D.Stops + ' / ' + D.Engine.Error);
    D.Engine.SetBreakpoints([38]);
    D.Expect([jcStepOver, jcStepOver, jcStepOver]);
    Ok := D.Engine.Call('plain', [1], V);
    Check('step over plain statements', Ok and (D.Stops = 'bp:38 step:39 step:40 step:41 '), D.Stops);
    D.Engine.SetBreakpoints([1, 2, 4, 7]);
    D.Expect([]);
    Ok := D.Engine.Run(SettingsScript);
    Check('breakpoints on a script''s settings', Ok and (D.Stops = 'bp:1 bp:2 bp:4 bp:7 '), D.Stops + ' / ' + D.Engine.Error);

    // A loop over a list takes its next value at its own line: no stop in the body before there is one
    Ok := D.Engine.Run('function each(list) {'#10'  let sum = 0;'#10'  for (const n of list) {'#10'    sum += n;'#10 +
      '  }'#10'  return sum;'#10'}');
    D.Engine.SetBreakpoints([4]);
    D.Expect([jcContinue, jcStepOver, jcStepOver]);
    Ok := Ok and D.Engine.Call('each', [LfsJsJson('[3,4]')], V);
    Check('breakpoint and steps in a for of', Ok and (V = 7) and (D.Stops = 'bp:4 bp:4 step:3 step:6 '), D.Stops + ' / ' +
      D.Engine.Error);

    // An error thrown stops where it is thrown, with its text
    D.Engine.SetBreakpoints([]);
    D.Engine.PauseOnErrors := true;
    D.Expect([]);
    Ok := D.Engine.Call('fail', [], V);
    Check('pause on errors', not Ok and (D.Stops = 'error:13 ') and (Pos('error=TypeError', D.Seen) = 1),
      D.Stops + ' / ' + D.Seen);
    // A throw statement stops too, once: not again in each frame it goes through
    D.Expect([]);
    Ok := D.Engine.Call('outer', [], V);
    Check('pause on a throw statement, once', not Ok and (D.Stops = 'error:16 ') and (Pos('raised', D.Seen) > 0) and
      (Pos('raised', D.Engine.Error) > 0), D.Stops + ' / ' + D.Seen + ' / ' + D.Engine.Error);
    // The line of the throw, not of the code after it
    D.Expect([]);
    Ok := D.Engine.Call('late', [1], V);
    Check('pause on errors at the throw''s line', not Ok and (D.Stops = 'error:20 '), D.Stops);
    D.Engine.PauseOnErrors := false;

    // Stop: the script ends with an error
    D.Engine.SetBreakpoints([4]);
    D.Expect([jcStop]);
    Ok := D.Engine.Call('run', [], V);
    Check('stop from a pause, at the line paused on', not Ok and (Pos('stopped by the debugger (line 4)', D.Engine.Error) > 0),
      D.Engine.Error);
    // Stop inside a try: the script's catch does not take it
    D.Expect([jcStop]);
    Ok := D.Engine.Call('guarded', [], V);
    Check('stop not caught by the script', not Ok and (Pos('stopped by the debugger', D.Engine.Error) > 0),
      D.Engine.Error + ' / ' + VarToStr(V));

    // A pause longer than the time limit (300 ms) is not counted
    D.Expect([]);
    D.SleepMs := 600;
    D.Engine.SetBreakpoints([9]);
    Ok := D.Engine.Call('run', [], V);
    D.SleepMs := 0;
    Check('a pause does not count in the time limit', Ok and (V = 7), D.Engine.Error);

    // A pause asked for: the script's next line
    D.Engine.SetBreakpoints([]);
    D.Expect([]);
    D.Engine.RequestPause;
    Ok := D.Engine.Call('add', [1, 1], V);
    Check('pause requested', Ok and (Pos('request:3 ', D.Stops) = 1), D.Stops);

    // While debugging, an endless loop is still stopped
    D.Expect([]);
    Started := GetTickCount;
    Ok := D.Engine.Call('slow', [], V);
    Check('endless loop stopped while debugging', not Ok and (Pos('ran longer', D.Engine.Error) > 0) and
      (GetTickCount - Started < 2000), D.Engine.Error);

    // Code of the program's own is gone past: its lines (2 to 4 too) are no breakpoint's; its error is told, and has
    // its line, where the script called it
    Ok := D.Engine.Run('function twiceOf(f) {'#10'  const v = f();'#10'  if (v > 9) throw new Error("too big");'#10 +
      '  return v * 2;'#10'}', true) and
      D.Engine.Run('function useHost(n) {'#10'  const a = twiceOf(() => n);'#10'  return a;'#10'}');
    D.Engine.SetBreakpoints([2, 3, 4]);
    D.Expect([]);
    Ok := Ok and D.Engine.Call('useHost', [1], V);
    Check('no breakpoint in the program''s own code', Ok and (V = 2) and (D.Stops = 'bp:2 bp:2 bp:3 '), D.Stops + ' / ' +
      D.Engine.Error);
    D.Engine.SetBreakpoints([]);
    D.Engine.PauseOnErrors := true;
    D.Expect([jcStepInto]);
    Ok := D.Engine.Call('useHost', [10], V);
    D.Engine.PauseOnErrors := false;
    Check('an error in it is the calling line''s', not Ok and (D.Stops = 'error:2 ') and
      (Pos('too big (line 2)', D.Engine.Error) > 0), D.Stops + ' / ' + D.Engine.Error);
    Ok := D.Engine.Run('const b = 1;'#10'const = 2;', true);
    Check('one that does not compile has its own line', not Ok and (Pos('(line 2)', D.Engine.Error) > 0), D.Engine.Error);
    // A file's: the file and its line, then the calling line; its own line alone while it runs itself
    Ok := D.Engine.RunFile(#10#10'function ofFile(n) {'#10'  return n.a.b;'#10'}', 'my kit (1).js') and
      D.Engine.Run('function useFile() {'#10#10'  return twiceOf(() => ofFile({}));'#10'}');
    Check('an error in a file names it', Ok and not D.Engine.Call('useFile', [], V) and
      (Pos(' (my kit (1).js line 4) (line 3)', D.Engine.Error) > 0), D.Engine.Error);
    Ok := D.Engine.Run('function throwHere() {'#10'  throw new Error("mine");'#10'}') and
      D.Engine.RunFile('function callBack(f) {'#10'  f();'#10'}', 'my kit (1).js');
    Check('one of the script''s own called by a file does not', Ok and not D.Engine.Run('callBack(throwHere)') and
      (D.Engine.Error = 'Error: mine (line 2)'), D.Engine.Error);
    Ok := D.Engine.RunFile('const c = 1;'#10'missing();', 'other.js');
    Check('a file that fails as it runs has its own line', not Ok and
      (D.Engine.Error = 'ReferenceError: missing is not defined (line 2)'), D.Engine.Error);

    // Without the debugger, nothing stops
    D.Engine.StopDebugging;
    D.Engine.SetBreakpoints([3, 8]);
    D.Expect([]);
    Ok := D.Engine.Call('run', [], V);
    Check('no pauses without the debugger', Ok and (V = 7) and (D.Stops = ''), D.Stops);
  finally
    D.Engine.Free;
    D.Free;
  end;
end;

const
  JsonScript =
    'function fromHost() { var o = Json(''{"a":[1,2,{"b":"x"}]}''); return o.a[2].b + o.a.length; }'#10 +
    'function toHost() { return Echo({a: 1, s: ''q"''}); }'#10 +
    'function dateToHost() { return Echo(new Date(0)); }'#10 +
    'function arr() { return [1, "two"]; }'#10 +
    'function jsonArg(o) { return o.n + 1; }'#10 +
    'function badJson() { try { Json("{bad"); return "no"; } catch (e) { return "caught " + e.name; } }'#10 +
    'function dbSetup() { return Exec("CREATE TABLE t (id INTEGER PRIMARY KEY, name TEXT, cash REAL, note TEXT);' +
      ' CREATE INDEX t_name ON t (name);"); }'#10 +
    'function dbFill() {'#10 +
    '  var n = Exec("INSERT INTO t (name, cash, note) VALUES (?, ?, ?)", "Bob", 12.5, null);'#10 +
    '  return n + Exec("INSERT INTO t (name, cash, note) VALUES (?, ?, ?)", "caf\u00e9", 7, {k: [1]});'#10 +
    '}'#10 +
    'function dbRead() {'#10 +
    '  var rows = Query("SELECT id, name, cash, note FROM t ORDER BY id");'#10 +
    '  return rows.length + "|" + rows[0].name + "|" + rows[0].cash + "|" + rows[0].note + "|" + rows[1].name +'#10 +
    '    "|" + JSON.parse(rows[1].note).k[0] + "|" + typeof rows[1].id;'#10 +
    '}'#10 +
    'function dbError(sql, v) { try { if (v === undefined) Exec(sql); else Exec(sql, v, v); return "none"; }' +
      ' catch (e) { return e.message; } }'#10 +
    'function dbCount() { return Query("SELECT count(*) AS n FROM t")[0].n; }'#10;

// A database of FileName, open
function OpenDb(const FileName: string): TLfsDatabase;
begin
  Result := TLfsDatabase.Create(nil);
  try
    Result.FileName := FileName;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

// Texts that are not for LFS: ^S and the like, code page switches in LFS text, stay as they are
procedure ExactTextTests(H: THost);
const
  Pattern = 'const p = /^Start/ ;';
  FileName = 'exact.txt';
var
  V: Variant;
  Ok: boolean;
  Formatted, Error: string;
  Expected: WideString;
begin
  H.Engine.AddFunction('Exact', HostExact, 1);
  H.Engine.Run('function exact(s) { return Exact(s) === s && Exact("/^Start/ ^G\u0393") === "/^Start/ ^G\u0393"; }' +
    'function same(s) { return s; }');
  Ok := H.Engine.Call('exact', [WideString('^Extra')], V);
  Check('a text to the host and back exactly', Ok and (V = true), H.Engine.Error);
  Ok := H.Engine.Call('same', [WideString('^Extra')], V);
  Check('a call''s result exactly', Ok and (H.Engine.CallText = '^Extra'), string(H.Engine.CallText));
  Ok := LfsFormatJs(Pattern, LfsJsFormatDefaults, Formatted, Error);
  Check('a pattern formatted keeps its ^', Ok and (Trim(Formatted) = 'const p = /^Start/;'), Formatted + Error);
  try
    LfsWriteFile(FileName, '/^Start/ ' + #$CE#$93);
    Expected := '/^Start/ ?';
    Expected[Length(Expected)] := WideChar($0393);
    Check('a UTF-8 file', LfsFileText(FileName) = Expected, '');
    LfsWriteFile(FileName, '^G' + #$C3);
    Check('a file of LFS text', LfsFileText(FileName) = WideString(WideChar($0393)), '');
  finally
    DeleteFile(FileName);
  end;
  Check('no file', LfsFileText(FileName) = '', '');
end;

// JSON, numbers and variables, as the language defines them: what quickjs-speed.patch does in its own way
procedure LanguageTests(H: THost);
type
  TProbe = record
    Name, Expression, Expected: string;
  end;
const
  Probes: array[0..22] of TProbe = (
    (Name: 'numbers as text';
     Expression: '[0.1 + 0.2, -0, 1e21, 1e-7, 0.001, 999999999.999999, 1 / 3, 4.35, 1.005, -0.5, 1e9, 123456.654321].join()';
     Expected: '0.30000000000000004,0,1e+21,1e-7,0.001,999999999.999999,0.3333333333333333,4.35,1.005,-0.5,1000000000,' +
       '123456.654321'),
    (Name: 'numbers as JSON';
     Expression: 'JSON.stringify([0.1 + 0.2, -0, 31.25, -7, 1e21, NaN, -Infinity])';
     Expected: '[0.30000000000000004,0,31.25,-7,1e+21,null,null]'),
    (Name: 'numbers of JSON';
     Expression: 'JSON.parse("[1,-1,0.1,-2.50,1e3,25E-1,2147483648,9007199254740993,12345678901234567890]").join()';
     Expected: '1,-1,0.1,-2.5,1000,2.5,2147483648,9007199254740992,12345678901234567000'),
    (Name: 'JSON''s 0 and -0';
     Expression: 'Object.is(JSON.parse("-0"), -0) && Object.is(JSON.parse("0"), 0)';
     Expected: 'true'),
    (Name: 'any number read back from its text';
     Expression: '(() => { let n = 1, bad = 0; for (let i = 0; i < 20000; i++) { n = (n * 48271) % 2147483647;' +
       ' const v = i & 1 ? n / 10 ** (i % 9) : n * 1.1 ** (i % 97 - 48);' +
       ' if (Number(String(v)) !== v || JSON.parse(JSON.stringify([v]))[0] !== v) bad++; } return bad; })()';
     Expected: '0'),
    (Name: 'names of a JSON object: twice, a number, __proto__';
     Expression: 'JSON.stringify(JSON.parse(''{"b":1,"a":2,"b":3,"1":4,"__proto__":5}''))';
     Expected: '{"1":4,"b":3,"a":2,"__proto__":5}'),
    (Name: 'an object in itself is no JSON';
     Expression: '(() => { const o = {a: [1]}; o.a.push(o); try { return JSON.stringify(o); } catch (e) { return e.message; } })()';
     Expected: 'circular reference'),
    (Name: 'an object twice is';
     Expression: '(() => { const s = {n: 1}; return JSON.stringify([s, {s}, s]); })()';
     Expected: '[{"n":1},{"s":{"n":1}},{"n":1}]'),
    (Name: 'toJSON gets its key';
     Expression: 'JSON.stringify([{toJSON(k) { return typeof k + k; }}, {x: {toJSON(k) { return k; }}}])';
     Expected: '["string0",{"x":"x"}]'),
    (Name: 'a replacer and an indent';
     Expression: 'JSON.stringify({a: [1, {b: 2}], c: "x"}, (k, v) => (v === 2 ? "two" : v), 1).replace(/\n/g, "/")';
     Expected: '{/ "a": [/  1,/  {/   "b": "two"/  }/ ],/ "c": "x"/}'),
    (Name: 'characters JSON escapes';
     Expression: 'JSON.stringify({"q\"": "a\tb\\\u0001\ud800"})';
     Expected: '{"q\"":"a\tb\\\u0001\ud800"}'),
    (Name: 'what JSON leaves out';
     Expression: 'JSON.stringify([undefined, () => 1, {a: undefined, f() {}, b: Object.create({c: 1})}])';
     Expected: '[null,null,{"b":{}}]'),
    (Name: 'a variable used before its let';
     Expression: '[() => { x; let x = 1; }, () => { let x = x + 1; }, () => { for (let i = 0; i < 2; i++) {' +
       ' if (i) return y; let y = 1; } }, () => { switch (1) { case 0: let x = 1; case 1: return x; } },' +
       ' () => { try { throw z; let z = 1; } finally { let z = 2; } }]' +
       '.map((f) => { try { return f(); } catch (e) { return e.name; } }).join()';
     Expected: 'ReferenceError,ReferenceError,ReferenceError,ReferenceError,ReferenceError'),
    (Name: 'variables set on every way, in loops, blocks and closures';
     Expression: '(() => { let s = "", n = 0; const f = []; for (let i = 0; i < 4; i++) { if (i === 1) continue;' +
       ' let k = i * 0.5; try { if (i > 2) break; k += 1; } finally { n += k; } f.push(() => (k += i)); }' +
       ' for (const g of f) s += g() + "/"; return s + n; })()';
     Expected: '1/4/4.5'),
    (Name: 'sums over the integers, of -0, texts and objects';
     Expression: '(() => { let a = 2147483647, b = -0, c = "a", d = 1.5; a += 1; a++; b += -0; d += null;' +
       ' d += true;' +
       ' c += { valueOf() { c = "z"; return "b"; } }; c += 1.5; return [a, Object.is(b, -0), c, d]; })()';
     Expected: '2147483649,true,ab1.5,2.5'),
    (Name: 'decimals compared';
     Expression: '[1.5 > 1, 1 < 1.5, 1.5 <= 1.5, NaN < 1.5, NaN >= 1.5, NaN !== NaN, 1.5 == "1.5", 1.5 === 1, ' +
       '0 === -0, null < 0.5, undefined < 0.5]';
     Expected: 'true,true,true,false,false,true,true,false,true,true,false'),
    (Name: 'what decimals leave over';
     Expression: '[-5.5 % 2, 5.5 % -2, Object.is(-4.5 % 1.5, -0), 5.5 % 0, 1 % Infinity, (350.25 + 540) % 360]';
     Expected: '-1.5,1.5,true,NaN,1,170.25'),
    (Name: 'Math with numbers and with others';
     Expression: '(() => { const q = Math.sqrt; return [q(2), q(16), q(-1), Object.is(q(-0), -0), q(), q("9"),' +
       ' q(4, 1), Math.floor({ valueOf: () => 2.5 }), Math.atan2(1), Math.atan2(0, -1),' +
       ' [1, 4].map(q), Math.max(1.5, 2)]; })()';
     Expected: '1.4142135623730951,4,NaN,true,NaN,3,2,2,NaN,3.141592653589793,1,2,2'),
    (Name: 'whole numbers at the ends of the integers';
     Expression: '[-4294967296 / 2, 4294967294 / 2, 4294967296 / 2, -2147483649 / 1, Math.trunc(-0.5) === 0, ' +
       '1e300 / 1]';
     Expected: '-2147483648,2147483647,2147483648,-2147483649,true,1e+300'),
    (Name: 'sorted by numbers, up and down, by a field, equal ones as they were';
     Expression: '(() => { const t = [2.5, 10, -1, 9, 0]; const c = [3, 1, 3, 2, 1].map((n, i) => ({ n, i }));' +
       ' const show = (s) => s.map((x) => x.n + "abcde"[x.i]).join("");' +
       ' return [t.toSorted((a, b) => a - b).join("/"), t.toSorted((a, b) => b - a).join("/"),' +
       ' show(c.toSorted((a, b) => a.n - b.n)), show(c.toSorted((a, b) => b.n - a.n))]; })()';
     Expected: '-1/0/2.5/9/10,10/9/2.5/0/-1,1b1e2d3a3c,3a3c2d1b1e'),
    (Name: 'sorted by what is not all numbers';
     Expression: '(() => { const got = []; const o = { get n() { got.push(1); return 2; } }; return [' +
       '[3, "1", undefined, null, 2].sort((a, b) => a - b), [{ n: 3 }, o, { n: "1" }].sort((a, b) => a.n - b.n)' +
       '.map((x) => x.n), got.length > 1, [10, 9, 1].sort(), ["b", "a"].sort()].join("|"); })()';
     Expected: ',1,2,3,|1,2,3|true|1,10,9|a,b'),
    (Name: 'sorted by true and false';
     Expression: '(() => { const t = []; for (let i = 0; i < 200; i++) t.push((i * 71) % 199);' +
       ' t.sort((a, b) => a > b); return t.every((v, i) => !i || t[i - 1] <= v); })()';
     Expected: 'true'),
    (Name: 'an error while sorting: all is still there';
     Expression: '(() => { const t = [5, 3, 1, 4, 2]; let n = 0; try { t.sort((a, b) => { if (++n > 3)' +
       ' throw "stop"; return a - b; }); } catch (e) { return e + t.toSorted(); } })()';
     Expected: 'stop1,2,3,4,5'));
var
  i: Integer;
  V: Variant;
  Ok: boolean;
begin
  for i := 0 to High(Probes) do
    begin
      Ok := H.Engine.Run('function probe() { return String(' + Probes[i].Expression + '); }') and
        H.Engine.Call('probe', [], V);
      Check(Probes[i].Name, Ok and (VarToStr(V) = Probes[i].Expected), H.Engine.Error + ' / ' + VarToStr(V));
    end;
end;

// Objects and arrays between the script and the host as JSON; the database, through host
// functions as the runner gives them (Query, Exec) and from Delphi
procedure JsonAndDatabaseTests(H: THost);
var
  V: Variant;
  Ok: boolean;
  FileName, Rows: string;
  i: Integer;
begin
  Check('json script runs', H.Engine.Run(JsonScript), H.Engine.Error);
  Ok := H.Engine.Call('fromHost', [], V);
  Check('JSON from the host is a value', Ok and (V = 'x3'), H.Engine.Error + ' / ' + VarToStr(V));
  Ok := H.Engine.Call('toHost', [], V);
  Check('an object to the host as JSON', Ok and (V = '{"a":1,"s":"q\""}'), H.Engine.Error + ' / ' + VarToStr(V));
  Ok := H.Engine.Call('dateToHost', [], V);
  Check('a date to the host as its string', Ok and (Pos('1970', VarToStr(V)) > 0) and (Copy(VarToStr(V), 1, 1) <> '"'),
    VarToStr(V));
  Ok := H.Engine.Call('arr', [], V);
  Check('an array returned as JSON', Ok and (V = '[1,"two"]'), H.Engine.Error + ' / ' + VarToStr(V));
  Ok := H.Engine.Call('jsonArg', [LfsJsJson('{"n":41}')], V);
  Check('a JSON argument of a call', Ok and (V = 42), H.Engine.Error + ' / ' + VarToStr(V));
  Ok := H.Engine.Call('jsonArg', [LfsJsJson('{n:')], V);
  Check('a bad JSON argument fails the call', not Ok and (Pos('SyntaxError', H.Engine.Error) > 0), H.Engine.Error);
  Ok := H.Engine.Call('badJson', [], V);
  Check('bad JSON from the host thrown', Ok and (V = 'caught SyntaxError'), H.Engine.Error + ' / ' + VarToStr(V));

  FileName := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) + 'LfsJsTest.db';
  DeleteFile(FileName);
  H.Db := OpenDb(FileName);
  try
    Ok := H.Engine.Call('dbSetup', [], V);
    Check('db: schema of two statements', Ok and (V = 0), H.Engine.Error + ' / ' + VarToStr(V));
    Ok := H.Engine.Call('dbFill', [], V);
    Check('db: inserts with values', Ok and (V = 2), H.Engine.Error + ' / ' + VarToStr(V));
    Ok := H.Engine.Call('dbRead', [], V);
    Check('db: rows as objects', Ok and (V = '2|Bob|12.5|null|caf' + Chr($E9) + '|1|number'),
      H.Engine.Error + ' / ' + VarToStr(V));
    Rows := string(H.Db.QueryJson('SELECT hex(name) AS h FROM t WHERE id = ?', [2]));
    Check('db: text stored as UTF-8', Rows = '[{"h":"636166C3A9"}]', Rows);
    Ok := H.Engine.Call('dbError', ['INSERT INTO t (name) VALUES (?)'], V);
    Check('db: too few values', Ok and (Pos('more parameters', VarToStr(V)) > 0), VarToStr(V));
    Ok := H.Engine.Call('dbError', ['INSERT INTO t (name) VALUES (?)', 'x'], V);
    Check('db: too many values, not run', Ok and (Pos('2 values given for 1', VarToStr(V)) > 0) and
      H.Engine.Call('dbCount', [], V) and (V = 2), VarToStr(V));
    Ok := H.Engine.Call('dbError', ['SELEC 1'], V);
    Check('db: an SQL error thrown', Ok and (Pos('syntax error', VarToStr(V)) > 0), VarToStr(V));
    Ok := H.Engine.Call('dbError', ['ATTACH ''' + StringReplace(FileName, '.db', '2.db', []) + ''' AS x'], V);
    Check('db: no ATTACH of a file', Ok and (Pos('not authorized', VarToStr(V)) > 0), VarToStr(V));
    Ok := H.Engine.Call('dbError', ['ATTACH ? AS x', StringReplace(FileName, '.db', '2.db', [])], V);
    Check('db: no ATTACH of a file named by a value', Ok and (Pos('not authorized', VarToStr(V)) > 0) and
      not FileExists(StringReplace(FileName, '.db', '2.db', [])), VarToStr(V));
    Ok := H.Engine.Call('dbError', ['ATTACH '''' AS x; DETACH x'], V);
    Check('db: ATTACH of a temporary database', Ok and (V = 'none'), VarToStr(V));
    Ok := H.Engine.Call('dbError', ['VACUUM INTO ''' + StringReplace(FileName, '.db', '3.db', []) + ''''], V);
    Check('db: no VACUUM INTO a file', Ok and (Pos('authorization denied', VarToStr(V)) > 0) and
      not FileExists(StringReplace(FileName, '.db', '3.db', [])), VarToStr(V));
    Ok := H.Engine.Call('dbError', ['VACUUM'], V);
    Check('db: VACUUM', Ok and (V = 'none'), VarToStr(V));
    // Floating point exceptions are unmasked here (Delphi 7's way): SQLite's own arithmetic is masked
    Rows := string(H.Db.QueryJson('SELECT 1e308 * 10 AS big, 1.0 / 0 AS div, ? AS b, sqrt(2) AS r', [true]));
    Check('db: infinity, division by zero, a boolean, math functions',
      Rows = '[{"big":null,"div":null,"b":1,"r":1.4142135623730951}]', Rows);
    // WAL and the statement cache: the same text again with other values, a schema change under
    // a cached statement, an error in one and its next run, more texts than the cache holds
    Rows := string(H.Db.QueryJson('PRAGMA journal_mode', []));
    Check('db: WAL mode', Rows = '[{"journal_mode":"wal"}]', Rows);
    Rows := string(H.Db.QueryJson('SELECT name FROM t WHERE id = ?', [1])) + string(H.Db.QueryJson('SELECT name FROM t WHERE id = ?', [99])) +
      string(H.Db.QueryJson('SELECT name FROM t WHERE id = ?', [1]));
    Check('db: a cached query with new values', Rows = '[{"name":"Bob"}][][{"name":"Bob"}]', Rows);
    H.Db.QueryJson('SELECT * FROM t WHERE id = 1', []);
    H.Db.Exec('ALTER TABLE t ADD COLUMN extra INTEGER DEFAULT 5', []);
    Rows := string(H.Db.QueryJson('SELECT * FROM t WHERE id = 1', []));
    Check('db: a cached query after a schema change', Pos('"extra":5', Rows) > 0, Rows);
    H.Db.Exec('CREATE TABLE u (k INTEGER PRIMARY KEY)', []);
    H.Db.Exec('INSERT INTO u VALUES (?)', [1]);
    try
      H.Db.Exec('INSERT INTO u VALUES (?)', [1]);
      Check('db: an error in a cached statement', false, 'no exception');
    except
      on E: ELfsDatabase do Check('db: an error in a cached statement', Pos('UNIQUE', E.Message) > 0, E.Message);
    end;
    Check('db: a cached statement after its error', H.Db.Exec('INSERT INTO u VALUES (?)', [2]) = 1, '');
    for i := 1 to 40 do
      H.Db.QueryJson('SELECT ? AS n' + StringOfChar(' ', i), [i]);
    Rows := string(H.Db.QueryJson('SELECT count(*) AS n FROM u', []));
    Check('db: more texts than the cache holds', (Rows = '[{"n":2}]') and
      (string(H.Db.QueryJson('SELECT ? AS n' + StringOfChar(' ', 1), [7])) = '[{"n":7}]'), Rows);
    // A transaction left open is rolled back when the database closes
    H.Db.Exec('BEGIN; INSERT INTO t (name) VALUES (?)', ['rolled back']);
    FreeAndNil(H.Db);
    H.Db := OpenDb(FileName);
    Ok := H.Engine.Call('dbCount', [], V);
    Check('db: an open transaction rolled back on close', Ok and (V = 2), H.Engine.Error + ' / ' + VarToStr(V));
  finally
    FreeAndNil(H.Db);
  end;
  Check('db: the WAL file merged on close', not FileExists(FileName + '-wal'), '');
  DeleteFile(FileName);
  try
    OpenDb(IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) + 'no such folder\x.db').Free;
    Check('db: a file that cannot be opened', false, 'no exception');
  except
    on E: ELfsDatabase do Check('db: a file that cannot be opened', Pos('cannot be opened', E.Message) > 0, E.Message);
  end;
end;

// The database as a program has it: rows as values, exact integers, blobs, transactions, the
// program's strings, files attached
procedure ProgramDatabaseTests;
var
  Db: TLfsDatabase;
  Rows: TLfsRows;
  Blob, V: Variant;
  FileName, Other: string;
  Big, Got: Int64;
  Ok: boolean;
  i: Integer;
begin
  FileName := IncludeTrailingPathDelimiter(GetEnvironmentVariable('TEMP')) + 'LfsJsProgram.db';
  Other := StringReplace(FileName, '.db', 'Attached.db', []);
  DeleteFile(FileName);
  DeleteFile(Other);
  Db := TLfsDatabase.Create(nil);
  try
    Db.FileName := FileName;
    Check('prog: closed until used', not Db.Active, '');
    Db.Exec('CREATE TABLE p (id INTEGER PRIMARY KEY, name TEXT, score REAL, big INTEGER, data BLOB)', []);
    Check('prog: opened by its first call', Db.Active, '');
    Big := Int64(1) shl 62 + 1;
    Blob := VarArrayCreate([0, 3], varByte);
    for i := 0 to 3 do Blob[i] := i * 85;
    Db.Exec('INSERT INTO p (name, score, big, data) VALUES (?, ?, ?, ?)', ['caf' + Chr($E9), 2.0, Big, Blob]);
    Check('prog: LastInsertId', Db.LastInsertId = 1, IntToStr(Db.LastInsertId));
    Rows := Db.Query('SELECT * FROM p', []);
    try
      Check('prog: fields', (Rows.Count = 1) and (Rows.Fields.CommaText = 'id,name,score,big,data'),
        Rows.Fields.CommaText);
      Check('prog: an integer', (VarType(Rows[0, 'id']) = varInteger) and (Rows[0, 'id'] = 1), VarToStr(Rows[0, 'id']));
      Check('prog: the program''s text', Rows[0, 'NAME'] = 'caf' + Chr($E9), VarToStr(Rows[0, 'name']));
      Check('prog: a whole real stays a Double', VarType(Rows[0, 'score']) = varDouble, IntToStr(VarType(Rows[0, 'score'])));
      Got := Rows[0, 'big'];
      Check('prog: an Int64, exact', (VarType(Rows[0, 'big']) = varInt64) and (Got = Big),
        VarToStr(Rows[0, 'big']));
      V := Rows[0, 'data'];
      Check('prog: a blob as bytes', (VarType(V) = varArray or varByte) and (VarArrayHighBound(V, 1) = 3) and
        (V[1] = 85) and (V[3] = 255), '');
      Check('prog: no such column', VarIsNull(Rows[0, 'nothere']), '');
    finally
      Rows.Free;
    end;
    Check('prog: QueryValue', Db.QueryValue('SELECT count(*) FROM p WHERE big = ?', [Big]) = 1, '');
    Check('prog: QueryValue of no row', VarIsNull(Db.QueryValue('SELECT id FROM p WHERE id = ?', [99])), '');
    Rows := Db.Query('SELECT 1 AS a; SELECT 2 AS b', []);
    try
      Check('prog: statements with other columns', (Rows.Count = 2) and (Rows.Fields.CommaText = 'a,b') and
        (Rows.Values[0, 0] = 1) and VarIsNull(Rows.Values[0, 1]) and VarIsNull(Rows.Values[1, 0]) and
        (Rows.Values[1, 1] = 2), Rows.Fields.CommaText);
    finally
      Rows.Free;
    end;
    Db.BeginTransaction;
    Check('prog: in a transaction', Db.InTransaction, '');
    Db.Exec('INSERT INTO p (name) VALUES (?)', ['gone']);
    Db.Rollback;
    Check('prog: rolled back', not Db.InTransaction and (Db.QueryValue('SELECT count(*) FROM p', []) = 1), '');
    Db.Exec('ATTACH ? AS o', [Other]);
    Ok := FileExists(Other);
    Db.Exec('DETACH o', []);
    Check('prog: a file attached (not restricted)', Ok, '');
    try
      Db.Exec('ATTACH ? AS o', [Other], [doRestricted]);
      Check('prog: restricted, no file attached', false, 'no exception');
    except
      on E: ELfsDatabase do Check('prog: restricted, no file attached', Pos('not authorized', E.Message) > 0, E.Message);
    end;
    Db.Exec('ATTACH ? AS o', [Other]);
    Db.Exec('DETACH o', []);
    Check('prog: unrestricted again after a restricted call', true, '');
    Db.Active := false;
    Check('prog: closed', not Db.Active and not Db.InTransaction, '');
    Db.FileName := ':memory:';
    Check('prog: in memory', Db.QueryValue('SELECT ? * 2', [21]) = 42, '');
  finally
    Db.Free;
  end;
  DeleteFile(FileName);
  DeleteFile(Other);
end;

const
  Script =
    'var count = 0;'#10 +                                   // 1
    'function add(a, b) { return a + b; }'#10 +             // 2
    'function greet(name) { return "Hello " + name; }'#10 + // 3
    'function bump() { return ++count; }'#10 +              // 4
    'function boom() { var o = null;'#10 +                  // 5
    '  return o.x;'#10 +                                    // 6
    '}'#10 +                                                // 7
    'function spin() { for (;;) {} }'#10 +                  // 8
    'function inf() { return 1 / 0; }'#10 +                 // 9
    'function nan() { return Math.sqrt(-1); }'#10 +         // 10
    'function useHost(x) { Log("x=" + x); return Twice(x); }'#10 + // 11
    'function fails() { return Fail(); }'#10 +              // 12
    'function catches() { try { Fail(); } catch (e) { return "caught " + e.message; } }'#10 + // 13
    'function reenter() { return HostAdd(20, 22); }'#10 +   // 14
    'function flag(b) { return !b; }'#10 +                  // 15
    'function text(s) { return s + "|" + s.length; }'#10 +  // 16
    'Log("loaded");'#10;                                    // 17

var
  H: THost;
  V: Variant;
  Ok: boolean;
  Started: Cardinal;
  E2: TLfsJs;
  Accented: string;
  Bytes: AnsiString;
  i: Integer;
begin
  // Floating point exceptions unmasked, as Delphi 7 has them (later versions mask them): the
  // setting the engine must mask while scripts run and give back after
  {$IFDEF CPUX64}
  SetMXCSR($1900);
  {$ELSE}
  Set8087CW($1332);
  {$ENDIF}
  H := THost.Create;
  H.Engine := TLfsJs.Create(64 shl 20, 500);
  try
    H.Engine.OnHost := H.Host;
    H.Engine.AddFunction('Log', HostLog, 1);
    H.Engine.AddFunction('Twice', HostTwice, 1);
    H.Engine.AddFunction('Fail', HostFail, 0);
    H.Engine.AddFunction('HostAdd', HostAdd, 2);
    H.Engine.AddFunction('Json', HostJson, 1);
    H.Engine.AddFunction('Echo', HostEcho, 1);
    H.Engine.AddFunction('Query', HostQuery, 1);
    H.Engine.AddFunction('Exec', HostExec, 1);

    Ok := H.Engine.Run(Script);
    Check('run the script', Ok and (H.Logged = 'loaded;'), H.Engine.Error + ' / logged ' + H.Logged);

    Ok := H.Engine.Call('add', [2, 3], V);
    Check('call with numbers', Ok and (V = 5) and (VarType(V) = varInteger), H.Engine.Error);
    Ok := H.Engine.Call('add', [0.5, 0.25], V);
    Check('call with fractions', Ok and (V = 0.75), H.Engine.Error);
    Ok := H.Engine.Call('greet', ['Bob'], V);
    Check('call with a string', Ok and (V = 'Hello Bob'), H.Engine.Error);
    // A letter of the code page (é in 1252, another letter in others): it goes as UTF-8 and comes back
    Accented := 'caf' + Chr($E9);
    Ok := H.Engine.Call('text', [Accented], V);
    Check('non-ASCII text round trip', Ok and (V = Accented + '|4'), H.Engine.Error + ' / got ' + VarToStr(V));
    Ok := H.Engine.Call('flag', [true], V);
    Check('booleans', Ok and (VarType(V) = varBoolean) and (V = false), H.Engine.Error);
    // LFS text: the script sees its letters in Unicode (^T: Turkish, 0xFD is a dotless i), and
    // text it gives back is LFS text again; letters the script writes go in a code page that has them
    H.Engine.Run('function lfsText(s) { return s.length + ":" + s.charCodeAt(2); } function echo(s) { return s; } function greek() { return "\u0393\u03b5\u03b9\u03b1"; }');
    Ok := H.Engine.Call('lfsText', ['^Tab' + #$FD], V);
    Check('LFS text decoded for the script', Ok and (V = '3:305'), H.Engine.Error + ' / ' + VarToStr(V));
    Ok := H.Engine.Call('echo', ['^1^Tab' + #$FD], V);
    Check('LFS text back from the script', Ok and (LfsColorlessWide(VarToStr(V)) = LfsColorlessWide('^Tab' + #$FD)) and (Copy(VarToStr(V), 1, 2) = '^1'),
      VarToStr(V));
    Ok := H.Engine.Call('greek', [], V);
    Check('a script''s letters in an LFS code page', Ok and (VarToStr(V) = '^G' + #$C3#$E5#$E9#$E1), VarToStr(V));

    // LFS text in a string keeps every byte, whatever the process code page; a Unicode Delphi's
    // letter above U+00FF goes in an LFS code page, the bytes' one switched back after it
    Bytes := '';
    for i := 1 to 255 do Bytes := Bytes + AnsiChar(i);
    Check('LFS text keeps its bytes', LfsBytes(LfsFromBytes(Bytes)) = Bytes, '');
    {$IFDEF UNICODE}
    Check('a Unicode letter in LFS text', LfsBytes('a' + #$0393 + 'b') = 'a^G' + AnsiChar($C3) + '^Lb', string(LfsBytes('a' + #$0393 + 'b')));
    {$ENDIF}
    Check('has a function', H.Engine.Has('add') and not H.Engine.Has('nothere') and not H.Engine.Has('count'), '');
    Ok := H.Engine.Call('nothere', [], V);
    Check('call of a missing function', not Ok and (Pos('no function nothere', H.Engine.Error) > 0), H.Engine.Error);

    H.Engine.Call('bump', [], V);
    Ok := H.Engine.Call('bump', [], V);
    Check('globals kept between calls', Ok and (V = 2), H.Engine.Error);

    H.Logged := '';
    Ok := H.Engine.Call('useHost', [21], V);
    Check('host functions', Ok and (V = 42) and (H.Logged = 'x=21;'), H.Engine.Error + ' / ' + H.Logged);

    Ok := H.Engine.Call('boom', [], V);
    Check('run-time error with its line', not Ok and (Pos('TypeError', H.Engine.Error) > 0) and
      (Pos('(line 6)', H.Engine.Error) > 0), H.Engine.Error);

    Ok := H.Engine.Call('fails', [], V);
    Check('host exception thrown in the script', not Ok and (Pos('the host refused', H.Engine.Error) > 0) and
      (Pos('(line 12)', H.Engine.Error) > 0), H.Engine.Error);
    Ok := H.Engine.Call('catches', [], V);
    Check('host exception caught by the script', Ok and (V = 'caught the host refused'), H.Engine.Error + ' / ' + VarToStr(V));

    Ok := H.Engine.Call('reenter', [], V);
    Check('host function calling back into the script', Ok and (V = 42), H.Engine.Error);

    Ok := H.Engine.Call('inf', [], V);
    Check('Infinity', Ok and (VarType(V) = varDouble), H.Engine.Error);
    Ok := H.Engine.Call('nan', [], V);
    Check('NaN', Ok and (VarType(V) = varDouble), H.Engine.Error);
    // The program's own floating point setting is back: a division by zero raises again
    try
      V := 1;
      V := V / (V - 1);
      Check('Delphi floating point exceptions back after calls', false, 'no exception');
    except
      on EZeroDivide do Check('Delphi floating point exceptions back after calls', true, '');
      on EInvalidOp do Check('Delphi floating point exceptions back after calls', true, '');
    end;

    Started := GetTickCount;
    Ok := H.Engine.Call('spin', [], V);
    Started := GetTickCount - Started;
    Check('endless loop stopped', not Ok and (Pos('ran longer than 500 ms', H.Engine.Error) > 0) and
      (Started < 2000), Format('%s after %d ms', [H.Engine.Error, Started]));
    Ok := H.Engine.Call('add', [1, 1], V);
    Check('engine usable after the stop', Ok and (V = 2), H.Engine.Error);

    E2 := TLfsJs.Create;
    try
      Ok := E2.Compile('function f() {'#10'  return 1 +;'#10'}');
      Check('syntax error with its line', not Ok and (Pos('SyntaxError', E2.Error) > 0) and
        (Pos('(line 2)', E2.Error) > 0), E2.Error);
      Ok := E2.Compile('function f() { return 1; }');
      Check('compile only', Ok and not E2.Has('f'), E2.Error);
      // Promise jobs run before a run or a call returns: a then's callback, an async function's rest
      Ok := E2.Run('var got = 0; Promise.resolve(2).then(v => { got = v; });' +
        'async function later() { await null; got += 40; }' +
        'function value() { return got; }');
      Ok := Ok and E2.Call('value', [], V) and (V = 2);
      Check('promise jobs of a run', Ok, E2.Error + ' / ' + VarToStr(V));
      Ok := E2.Call('later', [], V) and E2.Call('value', [], V) and (V = 42);
      Check('promise jobs of a call', Ok, E2.Error + ' / ' + VarToStr(V));
      // A rejected promise that nothing handles: its error, the call's result all the same
      Ok := E2.Run('async function wrong() { await null;'#10'  nothing.here; }'#10 +
        'function starts() { wrong(); return 7; }'#10 +
        'function handles() { wrong().catch(() => { got = 1; }); return 8; }'#10 +
        'function late() { const p = Promise.reject(1); Promise.resolve().then(() => p.catch(() => 0)); }'#10 +
        'async function throwsAtOnce() { throw new Error("at once"); }');
      Check('async functions run', Ok and (E2.Error = ''), E2.Error);
      Ok := E2.Call('starts', [], V);
      Check('an error in an async function', Ok and (V = 7) and (Pos('nothing is not defined (line 2)', E2.Error) > 0),
        E2.Error + ' / ' + VarToStr(V));
      Ok := E2.Call('value', [], V);
      Check('told once', Ok and (E2.Error = ''), E2.Error);
      Ok := E2.Call('handles', [], V);
      Check('one that is handled is none', Ok and (V = 8) and (E2.Error = ''), E2.Error);
      Ok := E2.Call('late', [], V);
      Check('nor one handled by a promise job', Ok and (E2.Error = ''), E2.Error);
      Ok := E2.Call('throwsAtOnce', [], V);
      Check('an async function that throws at once', Ok and (Pos('at once (line 6)', E2.Error) > 0), E2.Error);
      Ok := E2.Run('Promise.reject(3); Promise.reject(4);');
      Check('in the main code, what is no error too', Ok and (E2.Error = '3'), E2.Error);
      Ok := E2.Run('Promise.reject(5); throw new Error("own");');
      Check('the call''s own error goes before it', not Ok and (Pos('own (line 1)', E2.Error) > 0), E2.Error);
      Ok := E2.Call('value', [], V);
      Check('... and it is forgotten', Ok and (E2.Error = ''), E2.Error);
    finally
      E2.Free;
    end;
    ExactTextTests(H);
    LanguageTests(H);
    JsonAndDatabaseTests(H);
  finally
    H.Engine.Free;
    H.Free;
  end;
  DebuggerTests;
  ProgramDatabaseTests;
  Writeln(Failures, ' failed');
  ExitCode := Failures;
end.
