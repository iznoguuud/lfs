program LfsMultiTest;

// Tests of TLfsUIMultiProjectRunner: projects with the same button IDs, made here in a folder of %TEMP%, run at once
// over one TLfsInSim in the LFS Emulator. Prints PASS / FAIL per check; the exit code is the number of failures.
// dcc32 -U..\Source LfsMultiTest.dpr; LfsJs.dll and LfsSqlite.dll beside the program

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, Contnrs, ActiveX, InSim, LfsTypes, LfsInSim, LfsRace, LfsOutGauge, LfsOutSim, LfsUI,
  LfsUIProject, LfsUISettings, LfsUIObjects, LfsUIProjectRunner, LfsUIMultiProjectRunner, LfsEmulator, LfsUIProjectTest,
  LfsJs, LfsJsDebugger,
  LfsTestChecks in 'LfsTestChecks.pas';

const
  // %N: the project's name, %R: ms between its car updates, %K: whom it keeps out
  Script =
    'setCarUpdateInterval(%R);'#10 +
    'let updates = 0;'#10 +
    'function hit(ucid, id, cflags, text) { log("hit " + id + text); }'#10 +
    'function onCarUpdate() { updates++; }'#10 +
    'function onPlayerJoin(plid, ucid, name, car, inRace) { log("join " + plid + " " + inRace); }'#10 +
    'function onLap(plid) { log("lap of " + driverName(plid)); }'#10 +
    'function onGauges(plid, gear) { log("gear " + gear); }'#10 +
    'function onPhysics(data) { log("rpm " + data.rpm); }'#10 +
    'function onPacket(type, data) {'#10 +
    '  if (type === "NPL") log("told of a car");'#10 +
    '  if (type === "TINY" && data[2]) log("answered " + data[2]);'#10 +
    '}'#10 +
    '%J' +
    'log("bank " + JSON.stringify(getShared("bank")));'#10 +
    'function onProjectMessage(project, name, data) {'#10 +
    '  log(project + " says " + name + " " + JSON.stringify(data));'#10 +
    '  if (name === "ping") tellProjects("pong", { to: project });'#10 +
    '}'#10 +
    'function onShared(project, name, value) { log(project + " shares " + name + " " + JSON.stringify(value)); }'#10 +
    'function onCommand(ucid, name) {'#10 +
    '  if (name === "cam%N") setCamera({ x: %R, y: 0, z: 9 });'#10 +
    '  if (name === "lights%N") setLights("main", "red1");'#10 +
    '  if (name === "drive%N") aiControl(9, "throttle", %R / 1000);'#10 +
    '  if (name === "watch%N") setAiInfoInterval(9, 100);'#10 +
    '  if (name === "stop%N") aiControl(9, "stop");'#10 +
    '  if (name === "cone%N") for (let i = 0; i < 3; i++) placeObject("cone", i, %R);'#10 +
    '  if (name === "there%N") sendPacket("TINY", [0, 0, 77, 3]);'#10 +
    '  if (name === "count") { log("updates " + updates); updates = 0; }'#10 +
    '  if (name === "%N") show(ucid, "Menu");'#10 +
    '  if (name === "ping%N") { tellProjects("ping", [1, "a"]); log("told"); }'#10 +
    '  if (name === "bank%N") setShared("bank", { of: "%N" });'#10 +
    '  if (name === "db") {'#10 +
    '    dbExec("CREATE TABLE IF NOT EXISTS t (a)"); dbExec("INSERT INTO t VALUES (1)");'#10 +
    '    log("rows " + dbQuery("SELECT * FROM t").length);'#10 +
    '  }'#10 +
    '}'#10;
  JoinScript =
    'function onJoinRequest(ucid, name) { log("asked about " + name); return name !== "%K"; }'#10;
  Project =
    '<?xml version="1.0" encoding="UTF-8"?>'#13#10'<project>' +
    '<screen name="Hud" kind="overlay" autoshow="1"><ui>' +
    '<element type="button" id="200" left="0" top="0" width="40" height="8" bstyle="43" text="hud of %N" ' +
    'onclick="hit"/>' +
    '</ui></screen>' +
    '<screen name="Menu" kind="menu"><ui>' +
    '<element type="button" id="1" left="0" top="40" width="40" height="8" bstyle="43" text="menu of %N" ' +
    'onclick="hit"/>' +
    '<element type="button" id="2" left="0" top="50" width="40" height="8" bstyle="43" text="type in %N" typein="20" ' +
    'ontype="hit"/></ui></screen>' +
    '<script><![CDATA[%S]]></script></project>';

  // Where CheckTimers' script stops
  PauseLine = 16;
  TimerLine = 20;

type
  TLog = class(TStringList)
    procedure Line(Sender: TObject; const Text: string; Kind: TLfsLogKind);
    procedure Error(Sender: TObject; const ErrorMessage: string);
    procedure Change(Sender: TObject);
    // Another component on InSim1, which lets nobody join
    procedure Refuse(const Packet);
    // CheckTimers' script stopped at a breakpoint
    procedure Paused(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer; const Text: string);
  end;

var
  Folder: string;
  InSim1: TLfsInSim;
  Race: TLfsRace;
  OutGauge: TLfsOutGauge;
  OutSim: TLfsOutSim;
  Emulator: TLfsEmulator;
  Multi: TLfsUIMultiProjectRunner;
  Log: TLog;
  Changes: Integer;

procedure TLog.Line(Sender: TObject; const Text: string; Kind: TLfsLogKind);
begin
  Add(Text);
end;

procedure TLog.Error(Sender: TObject; const ErrorMessage: string);
begin
  Add(ErrorMessage);
end;

procedure TLog.Change(Sender: TObject);
begin
  Inc(Changes);
end;

procedure TLog.Refuse(const Packet);
begin
  if (TLfsBuffer(Packet)[1] = ISP_NPL) and (IS_NPL(Packet).NumP = 0) then
    InSim1.SendJoinAnswer(IS_NPL(Packet).UCID, false);
end;

// A project's file with the screens of Project and this script
function WriteProject(const Name, Script: string): string;
begin
  Result := Folder + Name + '.lfsproj';
  LfsWriteFile(Result, AnsiString(StringReplace(StringReplace(Project, '%S', Script, []), '%N', Name, [rfReplaceAll])));
end;

// ... with the script of them all. Out: whom it keeps out, '-' for one that is not asked
function MakeProject(const Name: string; Rate: Integer; const Out: string): string;
var
  Text: string;
begin
  if Out = '-' then
    Text := StringReplace(Script, '%J', '', [])
  else
    Text := StringReplace(Script, '%J', StringReplace(JoinScript, '%K', Out, []), []);
  Result := WriteProject(Name, StringReplace(Text, '%R', IntToStr(Rate), [rfReplaceAll]));
end;

// The line is in the log (of all since the last ClearLog), so many times
procedure CheckLog(const Name, Line: string; Times: Integer = 1);
var
  i, Found: Integer;
begin
  Found := 0;
  for i := 0 to Log.Count - 1 do
    if Log[i] = Line then Inc(Found);
  Check(Name, Found = Times, Format('"%s" %d times in: %s', [Line, Found, Log.CommaText]));
end;

// The ID in LFS of the button with the text, -1 for none
function ButtonOf(const Text: string): Integer;
var
  i: Integer;
begin
  for i := 0 to Emulator.Buttons.Count - 1 do
    if TLfsEmulatorButton(Emulator.Buttons[i]).Text = Text then
      begin
        Result := TLfsEmulatorButton(Emulator.Buttons[i]).ClickID;
        exit;
      end;
  Result := -1;
end;

procedure CheckShown(const Name, Text: string; Shown: boolean = true);
begin
  Check(Name, (ButtonOf(Text) >= 0) = Shown, Text);
end;

// The clock goes on
procedure Pass(Ms: Cardinal);
var
  Start: Cardinal;
begin
  Start := GetTickCount;
  while GetTickCount - Start < Ms do
    begin
      LfsDispatchMessages;
      Sleep(5);
    end;
end;

// ... until the line is in the log, 5 s at most
procedure PassUntil(const Line: string);
var
  Start: Cardinal;
begin
  Start := GetTickCount;
  while (Log.IndexOf(Line) < 0) and (GetTickCount - Start < 5000) do
    Pass(10);
end;

procedure Command(const Text: string);
begin
  Emulator.TypeLine(Text);
  Emulator.Process;
end;

procedure Joins(PLID: Byte; const Name: string);
begin
  Emulator.AddPlayer(PLID, 0, Name);
  Emulator.Process;
end;

procedure CheckIDs;
var
  IDs: TLfsButtonIDs;
  A, B: TLfsInSim;
  Own: Byte;
begin
  IDs := TLfsButtonIDs.Create(10, 12);
  A := TLfsInSim.Create(nil);
  B := TLfsInSim.Create(nil);
  try
    Check('an ID each', (IDs.Take(A, 1, 0) = 10) and (IDs.Take(B, 1, 0) = 11) and (IDs.Take(A, 2, 0) = 12));
    Check('the same button, the same ID', IDs.Take(B, 1, 0) = 11);
    Check('all on the screen: none left', IDs.Take(B, 2, 0) = -1);
    IDs.Take(B, 1, 5);
    IDs.Gone(11, 11, 0);
    Check('still on another screen', IDs.Take(B, 2, 0) = -1);
    IDs.Gone(11, 11, 5);
    Check('a deleted one keeps its ID', IDs.UserOf(11, Own) = B);
    Check('... until it is needed', (IDs.Take(A, 3, 0) = 11) and (IDs.UserOf(11, Own) = A) and (Own = 3));
    IDs.Release(A);
    Check('released', (IDs.UserOf(10, Own) = nil) and (IDs.Take(B, 4, 0) = 10));
  finally
    IDs.Free;
    A.Free;
    B.Free;
  end;
end;

procedure CheckRun;
var
  Gauges: OutGaugePack;
  Physics: TLfsOutSimData;
  i: Integer;
begin
  Multi.Add(MakeProject('one', 50, 'Bad'));
  Multi.AddLine('"' + MakeProject('two', 200, 'Worse') + '" move=0,8');
  Check('two projects', (Multi.Projects.Count = 2) and (Multi.Projects[1].Title = 'two') and
    (Multi.Projects[1].OverlayMove = '0,8') and Multi.ReadProjects and
    (Multi.Projects[1].Project.OverlayMove = '0,8'));
  Check('the same one again is refused', (Multi.Add(Folder + 'ONE.lfsproj') = nil) and (Multi.Projects.Count = 2));
  Check('one that is not there', (Multi.Add(Folder + 'none.lfsproj') = nil) and (Multi.Projects.Count = 2));

  Emulator.AddConnection(0, 'me', 'Me');
  Emulator.AddPlayer(1, 0, 'Me', 'XFG', true);
  Check('connected', Multi.Connect and Multi.Connected);
  Emulator.Process;
  CheckLog('the first one''s script', 'one: Script loaded');
  CheckLog('the second one''s', 'two: Script loaded');
  CheckLog('a car in the race already: the first', 'one: join 1 true');
  CheckLog('... the second', 'two: join 1 true');

  CheckShown('the same button ID: the first one''s', 'hud of one');
  CheckShown('... and the second one''s', 'hud of two');
  Log.Clear;
  Emulator.Click(ButtonOf('hud of two'));
  Emulator.Process;
  CheckLog('a click goes to its project', 'two: hit 200');
  CheckLog('... alone', 'one: hit 200', 0);
  Command('/i one');
  Command('/i two');
  CheckShown('a menu', 'menu of two');
  CheckShown('... closes the other project''s', 'menu of one', false);
  CheckShown('... not its HUD', 'hud of one');
  Command('/i one');
  CheckShown('and back', 'menu of one');
  CheckShown('... the other one closes', 'menu of two', false);
  Emulator.TypeIn(ButtonOf('type in one'), 'abc');
  Emulator.Process;
  CheckLog('a text typed goes to its project', 'one: hit 2abc');

  Check('the shortest interval asked for', Emulator.CarUpdateInterval = 50, IntToStr(Emulator.CarUpdateInterval));
  for i := 1 to 20 do
    Emulator.CarUpdate([LfsEmulatorCar(1, i, 0, 50)]);
  Command('/i count');
  CheckLog('car updates: every one for the first', 'one: updates 20');
  CheckLog('... every fourth for the second', 'two: updates 5');

  Log.Clear;
  Emulator.Lap(1, 60000, 60000, 1);
  Emulator.RemovePlayer(1);
  Emulator.Process;
  CheckLog('the race is as it was at the packet', 'one: lap of Me');
  CheckLog('... for both', 'two: lap of Me');

  Joins(2, 'Good');
  Check('both let a driver in', Emulator.InRace(2));
  Joins(3, 'Bad');
  Check('the first one keeps one out', not Emulator.InRace(3));
  Joins(3, 'Worse');
  Check('the second one keeps one out', not Emulator.InRace(3));
  CheckLog('the second was asked too', 'two: asked about Good');

  Log.Clear;
  Multi.Projects[0].Runner.Reload;
  Emulator.Process;
  CheckLog('an answer goes to the one that asked', 'one: told of a car');
  CheckLog('... alone', 'two: told of a car', 0);
  CheckLog('a script loaded again is told of the car', 'one: join 2 true');

  Log.Clear;
  FillChar(Gauges, SizeOf(Gauges), 0);
  Gauges.Gear := 4;
  Emulator.Gauges(Gauges);
  FillChar(Physics, SizeOf(Physics), 0);
  Physics.Drive.EngineAngVel := 0;
  Emulator.Physics(Physics);
  Emulator.Process;
  CheckLog('the gauges for the first', 'one: gear 3');
  CheckLog('... and the second', 'two: gear 3');
  CheckLog('the physics for the first', 'one: rpm 0');
  CheckLog('... and the second', 'two: rpm 0');

  // Messages and shared values
  Log.Clear;
  Command('/i pingone');
  PassUntil('one: two says pong {"to":"one"}');
  CheckLog('a message for the other', 'two: one says ping [1,"a"]');
  CheckLog('... not for the one that sent it', 'one: one says ping [1,"a"]', 0);
  CheckLog('answered', 'one: two says pong {"to":"one"}');
  Check('after the call that sent it', Log.IndexOf('one: told') < Log.IndexOf('two: one says ping [1,"a"]'),
    Log.CommaText);
  Command('/i bankone');
  PassUntil('two: one shares bank {"of":"one"}');
  CheckLog('a value the other is told of', 'two: one shares bank {"of":"one"}');
  Multi.Projects[1].Runner.Reload;
  CheckLog('... and finds as its script loads', 'two: bank {"of":"one"}');
  Multi.Projects[0].Runner.Reload;
  CheckLog('it stays when the one that set it is loaded again', 'one: bank {"of":"one"}');

  Command('/i db');
  Multi.Projects[0].Runner.Reload;
  Command('/i db');
  CheckLog('a database each', 'one: rows 2');
  CheckLog('... of its own', 'two: rows 2');

  Log.Clear;
  Multi.Projects[0].Free;
  Emulator.Process;
  PassUntil('two: one shares bank null');
  CheckLog('a project closed takes its values along', 'two: one shares bank null');
  CheckShown('... its buttons', 'hud of one', false);
  CheckShown('... its menu too', 'menu of one', false);
  CheckShown('the other''s stay', 'hud of two');
  Check('the car updates as the other one wants them', Emulator.CarUpdateInterval = 200,
    IntToStr(Emulator.CarUpdateInterval));
  Log.Clear;
  Emulator.Gauges(Gauges);
  Emulator.Process;
  CheckLog('the other has the gauges still', 'two: gear 3');

  Log.Clear;
  Multi.Add(MakeProject('three', 100, '-'));
  LfsDispatchMessages;
  Emulator.Process;
  CheckLog('one added meanwhile runs', 'three: Script loaded');
  CheckLog('... and is told of the cars', 'three: join 2 true');
  CheckLog('... which the other knows', 'two: join 2 true', 0);
  CheckShown('... its buttons are shown', 'hud of three');
  Joins(4, 'Good');
  CheckLog('it has no onJoinRequest: the other decides', 'two: asked about Good');
  Check('... and lets the driver in', Emulator.InRace(4));

  Log.Clear;
  Multi.Reload;
  Emulator.Process;
  CheckLog('all read again', 'three: Script loaded');
  CheckLog('... each', 'two: Script loaded');

  // Asked for join requests as it connected, with nobody left who decides
  Multi.Projects[0].Free;
  Joins(5, 'Worse');
  Check('nobody is asked: the driver is let in', Emulator.InRace(5));

  Emulator.Close;
  Emulator.Process;
  CheckLog('LFS ended', 'three: Disconnected from LFS');
  Check('not connected any more', not Multi.Connected and not OutGauge.Active);
  Log.Clear;
  Check('connected again', Multi.Connect);
  Emulator.Process;
  CheckLog('it runs again', 'three: Script loaded');
  Multi.Disconnect;
  CheckLog('ended', 'three: Disconnected from LFS');
end;

// setTimeout and setInterval where they fail, wait for the debugger and are of several projects; the rest of them is in
// timers.test.js
procedure CheckTimers;
const
  Ticks =
    'function onCommand(ucid, name) {'#10 +
    '  if (name === "text") setTimeout("log(1)", 10);'#10 +
    '  if (name === "fails") {'#10 +
    '    setTimeout(() => missing(), 20);'#10 +
    '    setTimeout(log, 20, "the next one");'#10 +
    '    let n = 0;'#10 +
    '    const id = setInterval(() => {'#10 +
    '      log("turn " + ++n);'#10 +
    '      if (n === 3) clearInterval(id);'#10 +
    '      if (n === 2) throw new Error("turned");'#10 +
    '    }, 20);'#10 +
    '  }'#10 +
    '  if (name === "waits") waits();'#10 +
    '  if (name === "pause") {'#10 +
    '    setTimeout(log, 30, "waited for it");'#10 +
    '    log("goes on");'#10 +
    '  }'#10 +
    '  if (name === "inside") {'#10 +
    '    setTimeout(() => {'#10 +
    '      log("in a timer");'#10 +
    '    }, 10);'#10 +
    '    setTimeout(log, 60, "of the script before");'#10 +
    '  }'#10 +
    '  if (name === "clear") clearTimeout(1);'#10 +
    '}'#10 +
    'async function waits() {'#10 +
    '  await new Promise((resolve) => setTimeout(resolve, 20));'#10 +
    '  log("waited");'#10 +
    '  missing();'#10 +
    '}'#10 +
    'function onTrack(track) { log("track " + track + trackName()); }'#10 +
    'function onPlayerRename(ucid, name, oldName) {'#10 +
    '  log(ucid + ": " + oldName + ", " + name + ", " + driverName(1));'#10 +
    '}'#10;
  Other =
    'let last = 0;'#10 +
    'setInterval(() => log("tick " + ++last), 20);'#10 +
    'function onTrack(track) { log("track " + track); }'#10;
var
  Runner: TLfsUIProjectRunner;
begin
  Multi.Projects.Clear;
  Multi.Add(WriteProject('ticks', Ticks));
  Multi.Add(WriteProject('other', Other));
  Multi.Projects[1].Enabled := false;
  Runner := Multi.Projects[0].Runner;
  Emulator.AddPlayer(1, 0, 'Me', 'XFG', true);
  Log.Clear;
  Multi.Connect;
  Emulator.Process;
  CheckLog('the track is told as LFS is there', 'ticks: track BL1BL1');

  Command('/i text');
  CheckLog('a text to run is refused where it is given', 'ticks: Script error in onCommand: TypeError: ' +
    'setTimeout takes a function and the ms (line 2)');
  Command('/i fails');
  PassUntil('ticks: turn 3');
  Pass(100);
  CheckLog('an error in a timer', 'ticks: Script error in a timer: ReferenceError: missing is not defined (line 4)');
  CheckLog('... the next one runs', 'ticks: the next one');
  CheckLog('an error in an interval', 'ticks: Script error in a timer: Error: turned (line 10)');
  CheckLog('... it goes on', 'ticks: turn 3');
  CheckLog('... until it is cleared', 'ticks: turn 4', 0);
  Command('/i waits');
  PassUntil('ticks: waited');
  CheckLog('after an await', 'ticks: waited');
  CheckLog('... an error too', 'ticks: Script error in a timer: ReferenceError: missing is not defined (line 29)');

  // Stopped in the debugger: what is due and what happens meanwhile waits
  Emulator.CarUpdate([LfsEmulatorCar(1, 0, 0, 0)]);
  Runner.Debugger.OnPause := Log.Paused;
  Runner.Debugger.SetBreakpoints([PauseLine, TimerLine], ['', '']);
  Runner.Debugger.Enabled := true;
  Log.Clear;
  Command('/i pause');
  PassUntil('ticks: waited for it');
  CheckLog('a timer due in a pause runs after it', 'ticks: waited for it');
  Check('... and after what was stopped', (Log.IndexOf('paused') >= 0) and
    (Log.IndexOf('ticks: goes on') > Log.IndexOf('resumed')) and
    (Log.IndexOf('ticks: waited for it') > Log.IndexOf('ticks: goes on')), Log.CommaText);
  CheckLog('a name changed meanwhile', 'ticks: 0: Me, Myself, Myself');
  CheckLog('... and the track', 'ticks: track SO1SO1');
  Emulator.Rename(0, 'Me');
  Emulator.Track := 'BL1';
  Emulator.Process;
  Log.Clear;
  Command('/i inside');
  PassUntil('resumed');
  Pass(150);
  CheckLog('loaded again while a timer is stopped', 'ticks: Script loaded');
  CheckLog('... its rest does not run', 'ticks: in a timer', 0);
  CheckLog('... nor what waited', 'ticks: of the script before', 0);
  Runner.Debugger.Enabled := false;
  Command('/i pause');
  PassUntil('ticks: waited for it');
  CheckLog('... and new ones do', 'ticks: waited for it');

  // Of two projects, each with its own
  Log.Clear;
  Multi.Projects[1].Enabled := true;
  LfsDispatchMessages;
  Emulator.Process;
  CheckLog('one that joins later is told the track', 'other: track BL1');
  Command('/i clear');
  PassUntil('other: tick 3');
  CheckLog('another project''s timer of the same number runs on', 'other: tick 3');
  Multi.Projects[1].Enabled := false;
  Log.Clear;
  Pass(100);
  Check('switched off: no more', Log.Count = 0, Log.CommaText);
  Multi.Projects[1].Enabled := true;
  LfsDispatchMessages;
  Emulator.Process;
  PassUntil('other: tick 1');
  Emulator.Close;
  Emulator.Process;
  Multi.Disconnect;
  Log.Clear;
  Pass(100);
  Check('nor without LFS', Log.Count = 0, Log.CommaText);
  Emulator.Track := 'KY1';
  Multi.Connect;
  Emulator.Process;
  CheckLog('the track of the next connection, once', 'other: track KY1');
  CheckLog('... not that of the last', 'other: track BL1', 0);
  Multi.Disconnect;
  Emulator.Track := 'BL1';
  Emulator.RemovePlayer(1);
end;

procedure TLog.Paused(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer; const Text: string);
var
  Debugger: TLfsJsDebugger;
begin
  Debugger := Sender as TLfsJsDebugger;
  Add('paused');
  if Line = PauseLine then
    begin
      Emulator.Rename(0, 'Myself');
      Emulator.Track := 'SO1';
      Emulator.Process;
      Pass(100);
      Add('resumed');
      Debugger.Resume(jcContinue);
    end
  else
    begin
      Pass(20);
      Add('resumed');
      Multi.Projects[0].Runner.Reload;
    end;
end;

// /i run, typed by the driver here, then on a server by a player and an admin
procedure CheckCommand;
begin
  Log.Clear;
  Emulator.Messages.Clear;
  Command('/i run');
  CheckLog('/i run lists them', '1 two: running');
  Check('... in LFS too', Emulator.Messages.IndexOf('2 three: running') >= 0, Emulator.Messages.CommaText);
  Command('!run three off');
  CheckShown('one switched off', 'hud of three', false);
  CheckLog('... told', '2 three: off');
  CheckShown('... the other stays', 'hud of two');
  Log.Clear;
  Command('/i RUN 2');
  CheckLog('on again, by its number, and running at once', '2 three: running');
  CheckShown('... its HUD is there', 'hud of three');
  Command('/i run three reload');
  CheckLog('read again', 'three: Script loaded', 2);
  Log.Clear;
  Command('/i run nobody');
  CheckLog('none of that name', 'There is no project nobody here. /i run lists them');
  Command('/i run move');
  CheckLog('nothing drawn over LFS to move', 'No project draws anything over LFS now');
  Emulator.TypeLine('/i run move', 7);
  Emulator.Process;
  CheckLog('... the same for a guest of a server, the driver here', 'No project draws anything over LFS now', 2);
  Command('/i runner');
  CheckLog('another command is the projects''', 'There is no project ner here. /i run lists them', 0);

  Multi.Disconnect;
  InSim1.Host := true;
  Multi.Connect;
  Emulator.AddConnection(7, 'bob', 'Bob', true);
  Emulator.Process;
  Emulator.Messages.Clear;
  Emulator.TypeLine('/i run three off', 7);
  Emulator.Process;
  CheckShown('a player may not', 'hud of three');
  Check('... and is told', Emulator.Messages.CommaText = '"7: /i run is for admins"', Emulator.Messages.CommaText);
  Emulator.SetAdmin(7, true);
  Emulator.TypeLine('/i run three off', 7);
  Emulator.Process;
  CheckShown('an admin may, from now on', 'hud of three', false);
  Check('... told to them', Emulator.Messages.IndexOf('7: 2 three: off') >= 0, Emulator.Messages.CommaText);
  Command('/i run three');
  Pass(50);
  Emulator.Process;
  CheckShown('the host may', 'hud of three');
  Multi.Disconnect;
  Emulator.RemoveConnection(7);
  InSim1.Host := false;
end;

// What there is once: it stays with the project that has it
procedure CheckOnce;
var
  Camera: IS_CPP;
begin
  Multi.Connect;
  Emulator.Process;
  Command('/i theretwo');
  CheckLog('the answer to a packet a script sent, with its ReqI', 'two: answered 77');
  CheckLog('... to that project alone', 'three: answered 77', 0);
  Command('/i conetwo');
  Command('/i conethree');
  Check('the objects of both', Emulator.ObjectCount = 6, IntToStr(Emulator.ObjectCount));
  Command('/i camtwo');
  Command('/i lightstwo');
  Command('/i camthree');
  Command('/i lightsthree');
  Multi.Projects[0].Enabled := false;
  Check('one that ends leaves the other its camera', Emulator.IsFreeCamera(Camera) and
    (Camera.Pos.X = 100 * 65536), IntToStr(Camera.Pos.X));
  Check('... and its lights', Emulator.Lights = 1, IntToStr(Emulator.Lights));
  Check('... and its objects', (Emulator.ObjectCount = 3) and (Emulator.Objects[0].Y = 100 * 16),
    IntToStr(Emulator.ObjectCount));
  Multi.Projects[1].Enabled := false;
  Check('the last one gives LFS its camera back', not Emulator.IsFreeCamera(Camera));
  Check('... and its lights', Emulator.Lights = -1, IntToStr(Emulator.Lights));
  Multi.Projects[0].Enabled := true;
  Multi.Projects[1].Enabled := true;
  Multi.Disconnect;
end;

// An AI car: the first one drives it, the other can look on
procedure CheckAiCar;
const
  Refused = 'three: two drives car 9: aiControl does nothing for it';

  function Throttle: Integer;
  begin
    Result := Round(Emulator.AiInput(9, CS_THROTTLE) / 65.535);
  end;

begin
  Log.Clear;
  Multi.Connect;
  Emulator.AddPlayer(9, 0, 'AI 1', 'XFG', false, true);
  Emulator.Process;
  Command('/i drivetwo');
  Command('/i drivethree');
  Command('/i drivethree');
  Check('the first one drives an AI car', Throttle = 200, IntToStr(Throttle));
  CheckLog('the other is told, once', Refused);
  Command('/i watchthree');
  Multi.Projects[0].Enabled := false;
  Check('it ends: the car is let go', Emulator.AiInput(9, CS_STOP_CONTROL) >= 0);
  Check('... and the other still told of it', Emulator.AiInput(9, CS_REPEAT_AI_INFO) = 10,
    IntToStr(Emulator.AiInput(9, CS_REPEAT_AI_INFO)));
  Command('/i drivethree');
  Check('now the other can', Throttle = 100, IntToStr(Throttle));
  Multi.Projects[0].Enabled := true;
  Command('/i drivetwo');
  CheckLog('and has it', 'two: three drives car 9: aiControl does nothing for it');
  Command('/i stopthree');
  Command('/i drivetwo');
  Check('let go by stop', Throttle = 200, IntToStr(Throttle));
  Emulator.StartRace(5);
  Emulator.Process;
  Command('/i drivethree');
  Check('a race start gives it back', Throttle = 100, IntToStr(Throttle));
  Multi.Disconnect;
  Emulator.LfsVersion := '0.7F';
  Log.Clear;
  Multi.Connect;
  Emulator.Process;
  Emulator.StartRace(5);
  Emulator.Process;
  Command('/i drivetwo');
  Command('/i watchtwo');
  CheckLog('an LFS without control of AI cars: told once',
    'two: LFS 0.7F has no control of AI cars (0.7F5 has): aiControl, aiHelp and setAiInfoInterval do nothing');
  Multi.Disconnect;
  Emulator.LfsVersion := '0.8B';
  Emulator.RemovePlayer(9);
end;

procedure CheckAgain;
begin
  Multi.RetryInterval := 100;
  Multi.Projects[1].Enabled := false;
  Multi.Connect;
  Emulator.Process;
  Log.Clear;
  Emulator.Close;
  Emulator.Process;
  Check('LFS is gone: it waits', Multi.Waiting and not Multi.Connected and
    (Multi.Projects[0].State = 'waiting for LFS'), Multi.Projects[0].State);
  CheckLog('... told', 'The connection to LFS is lost. Trying again until it is back');
  Multi.Projects[1].Enabled := true;
  PassUntil('two: Script loaded');
  Emulator.Process;
  Check('it comes back by itself', Multi.Connected and not Multi.Waiting);
  CheckLog('the scripts run again', 'two: Script loaded');
  CheckShown('... their HUDs are there', 'hud of two');
  CheckShown('... that of one switched on meanwhile too', 'hud of three');
  Emulator.Close;
  Emulator.Process;
  Multi.Disconnect;
  Pass(400);
  Check('not after Disconnect', not Multi.Connected and not Multi.Waiting);
end;

procedure CheckList;
var
  Other: TLfsUILink;
begin
  Multi.Projects.Clear;
  Multi.Projects.Clear;
  Multi.AddLine('two.lfsproj', Folder);
  Multi.AddLine('three.lfsproj', Folder);
  Log.Clear;
  Multi.Connect;
  Emulator.Process;
  CheckLog('HUDs over each other', 'three: its HUDs cover those of two. move=0,4 shows them below');
  CheckCommand;
  Multi.Projects[1].OverlayMove := '0,4';
  Log.Clear;
  CheckOnce;
  CheckLog('not any more', 'three: its HUDs cover those of two. move=0,4 shows them below', 0);
  CheckAiCar;
  CheckAgain;
  Multi.Projects.Clear;

  // As a form file sets them: read as they are connected
  TLfsUIProjectRun(Multi.Projects.Add).FileName := Folder + 'two.lfsproj';
  TLfsUIProjectRun(Multi.Projects.Add).FileName := Folder + 'none.lfsproj';
  Multi.Projects[0].OverlayMove := '2,2';
  Check('set, not read yet', (Multi.Projects[0].Project = nil) and (Multi.Projects[0].DisplayName = 'two'));
  Log.Clear;
  Check('read by Connect', Multi.Connect and (Multi.Projects[0].Project.OverlayMove = '2,2') and
    (Multi.Projects[1].Project = nil));
  CheckLog('one that is not there is told', 'none: Project not found: ' + Folder + 'none.lfsproj');
  Emulator.Process;
  CheckShown('the other runs', 'hud of two');
  Multi.Projects[1].FileName := Folder + 'three.lfsproj';
  LfsDispatchMessages;
  Emulator.Process;
  CheckShown('another file while connected: it runs', 'hud of three');
  Multi.Projects.Clear;
  Emulator.Process;
  Check('all closed, still connected', Multi.Connected and (Emulator.Buttons.Count = 0));
  Multi.Disconnect;
  Multi.AddLine('three.lfsproj run=0', Folder);
  Log.Clear;
  Check('none is on: it connects all the same', Multi.Connect and (Multi.Projects.Running = 0));
  Emulator.Process;
  Check('... and it is told', (Log.Count = 1) and (Pos('Connected to LFS ', Log[0]) = 1), Log.CommaText);
  Multi.Projects[0].Enabled := true;
  Emulator.Process;
  CheckShown('... and one switched on then runs', 'hud of three');
  Multi.Disconnect;
  Multi.Projects.Clear;

  LfsWriteFile(Folder + 'all.lfsrun', AnsiString('# both'#13#10'one.lfsproj run=0'#13#10#13#10 +
    '  two.lfsproj  move=4,0'#13#10 + Folder + 'three.lfsproj'#13#10'none.lfsproj move=x'#13#10));
  Log.Clear;
  Multi.AddList(Folder + 'all.lfsrun');
  Check('the projects of a list', (Multi.Projects.Count = 4) and (Multi.Projects[1].OverlayMove = '4,0') and
    not Multi.Projects[0].Enabled and Multi.Projects[1].Enabled, IntToStr(Multi.Projects.Count));
  Check('a wrong place is told', (Log.Count = 1) and (Pos('"x"', Log[0]) > 0) and (Multi.Projects[3].OverlayMove = ''),
    Log.CommaText);
  Multi.Projects[0].OverlayMove := '0,8';
  Multi.SaveList(Folder + 'saved.lfsrun');
  Check('the list written', LfsFileText(Folder + 'saved.lfsrun') = Folder + 'one.lfsproj move=0,8 run=0'#13#10 +
    Folder + 'two.lfsproj move=4,0'#13#10 + Folder + 'three.lfsproj'#13#10 + Folder + 'none.lfsproj'#13#10);
  Check('there is one to run', Multi.ReadProjects);
  CheckLog('one of it not there', 'none: Project not found: ' + Folder + 'none.lfsproj');
  Multi.AddList(Folder + 'nothing.lfsrun');
  CheckLog('no list', 'List not found: ' + Folder + 'nothing.lfsrun');

  Other := TLfsUILink.Create(nil);
  Other.OnPacket := Log.Refuse;
  Other.InSim := InSim1;
  InSim1.Flags := InSim1.Flags + [AF_ISF_REQ_JOIN];
  InSim1.Active := true;
  Emulator.Process;
  Joins(6, 'Good');
  Other.Free;
  Check('not connected by it: it takes no part', not Multi.Connected and not Emulator.InRace(6) and
    (Emulator.Buttons.Count = 0));

  Check('connected with them', Multi.Connect);
  Emulator.Process;
  CheckShown('the last one runs', 'hud of three');
  CheckShown('not the one that is off', 'hud of one', false);
  Check('two run', Multi.Projects.Running = 2, IntToStr(Multi.Projects.Running));
  Changes := 0;
  Multi.OnChange := Log.Change;
  Multi.Projects[0].Enabled := true;
  LfsDispatchMessages;
  Emulator.Process;
  CheckShown('switched on: it runs', 'hud of one');
  Check('... and is told', Changes > 0);
  Multi.Projects[2].Enabled := false;
  Emulator.Process;
  CheckShown('switched off: it ends', 'hud of three', false);
  CheckShown('... alone', 'hud of two');
  Check('it stays in the list', (Multi.Projects.Count = 4) and (Multi.Projects.Running = 2));
  FreeAndNil(Multi);
  Emulator.Process;
  Check('freed while they run: nothing left', (Emulator.Buttons.Count = 0) and not InSim1.Active);
end;

// Constants of the script marked as settings, and the values chosen for them
procedure CheckSettings;
const
  Script =
    'const PRICE = 150; // setting: Price of a tow, $ [0 to 1000]'#13#10 +
    'const PART = 0.5; // setting: A part [0.25, 0.5, 1]'#13#10 +
    'const TELL = true; // setting: Tell everybody'#13#10 +
    'const WORD = "a; b"; // setting: A word'#13#10 +
    'const LEVEL = "easy"; // setting: How hard [easy, very hard]'#13#10 +
    'const OTHER = 7; // no setting'#13#10;
  Wrongs: array[0..10] of string = ('  const A = 1; // setting: Not at the start', 'let A = 1; // setting: No constant',
    'const A = 1; // setting:', 'const A = [1]; // setting: A list', 'const A = 5; // setting: Out of it [6 to 9]',
    'const A = 5; // setting: None of them [6, 9]', 'const A = 5; // setting: Which [low to high]',
    'const A = true; // web: discord.com', 'const A = 1; // web: discord.com', 'const A = false; // web:',
    'const A = false; // web: https://discord.com/api');
var
  Settings: TLfsUISettings;
  FileName, Text: string;
  Run: TLfsUIProjectRun;
  i: Integer;
begin
  FileName := LfsUISettingsFile(Folder);
  Settings := TLfsUISettings.Create(Script);
  try
    Settings.Load(FileName);
    Check('a script''s settings', (Settings.Count = 5) and (Settings.Problems.Count = 0), Settings.Problems.CommaText);
    Check('what they are', (Settings[0].Title = 'Price of a tow, $') and (Settings[0].Range = '0 to 1000') and
      (Settings[1].Choices.CommaText = '0.25,0.5,1') and (Settings[2].Kind = stSwitch) and (Settings[3].Own = 'a; b'));
    Check('their own values: the script as it is', (Settings.Applied = Script) and (Settings.Chosen = ''));
    Check('what does not fit', (Settings[0].Problem('1001') <> '') and (Settings[0].Problem('2x') <> '') and
      (Settings[1].Problem('0.3') <> '') and (Settings[2].Problem('yes') <> '') and
      (Settings[4].Problem('hard') <> ''));
    Settings[0].Value := '010';
    Settings[1].Value := '0.50';
    Settings[2].Value := 'false';
    Settings[3].Value := '"x"; // \';
    Settings[4].Value := 'very hard';
    Text := Settings.Applied;
    Check('in the script, a text quoted', Pos('const WORD = "\"x\"; // \\"; // setting: A word'#13#10, Text) > 0, Text);
    Check('a number that is the same is none chosen',
      Settings.Chosen = 'PRICE=010, TELL=false, WORD="x"; // \, LEVEL=very hard', Settings.Chosen);
    Settings.Save;
  finally
    Settings.Free;
  end;
  Settings := TLfsUISettings.Create(Script);
  try
    Settings.Load(FileName);
    Check('kept in their file', (Settings.Applied = Text) and (Settings.Problems.Count = 0), Settings.Applied);
    for i := 0 to Settings.Count - 1 do
      Settings[i].Value := Settings[i].Own;
    Settings.Save;
    Check('no file for the script''s own', not FileExists(FileName));
    LfsWriteFile(FileName, AnsiString('; a comment'#13#10'PRICE=5000'#13#10'GONE=1'#13#10'TELL = false'#13#10));
    Settings.Load(FileName);
    Check('one that no longer fits is told and left out', (Settings.Problems.Count = 1) and
      (Settings.Chosen = 'TELL=false'), Settings.Problems.CommaText + Settings.Chosen);
    DeleteFile(FileName);
  finally
    Settings.Free;
  end;
  for i := 0 to High(Wrongs) do
    begin
      Settings := TLfsUISettings.Create('//'#13#10 + Wrongs[i]);
      try
        Check('no setting: ' + Wrongs[i], (Settings.Count = 0) and (Settings.Problems.Count = 1) and
          (Pos('(line 2)', Settings.Problems[0]) > 0), Settings.Problems.CommaText);
      finally
        Settings.Free;
      end;
    end;

  LfsWriteFile(Folder + 'set.lfsproj', AnsiString(StringReplace(StringReplace(Project, '%N', 'set', [rfReplaceAll]),
    '%S', Script + 'log([PRICE, PART, TELL, WORD, LEVEL].join());', [])));
  Multi := TLfsUIMultiProjectRunner.Create(nil);
  Multi.InSim := InSim1;
  Multi.OnLog := Log.Line;
  Run := Multi.AddLine('set.lfsproj', Folder);
  Check('its settings are counted before it runs', (Run.SettingCount = 5) and (Run.ChosenCount = 0));
  Log.Clear;
  Multi.Connect;
  Emulator.Process;
  CheckLog('a project runs with its own', 'set: 150,0.5,true,a; b,easy');
  Settings := Run.Settings;
  try
    Settings.Find('PRICE').Value := '300';
    Settings.Find('WORD').Value := 'c';
    Settings.Save;
    Run.Reload;
  finally
    Settings.Free;
  end;
  CheckLog('changed while it runs: at once', 'set: 300,0.5,true,c,easy');
  CheckLog('... and told', 'set: Settings: PRICE=300, WORD=c');
  Check('... and counted', (Run.SettingCount = 5) and (Run.ChosenCount = 2));
  Run.FileName := 'gone.lfsproj';
  Check('none of a project that cannot be read', (Run.SettingCount = 0) and (Run.ChosenCount = 0));

  // An address on the web, here one of this computer where nobody listens
  LfsWriteFile(Folder + 'web.lfsproj', AnsiString(StringReplace(StringReplace(Project, '%N', 'web', [rfReplaceAll]),
    '%S', 'const WEB = false; // web: 127.0.0.1:9'#13#10 +
    'const HOOK = ""; // setting: Where to'#13#10 +
    'function onWebAnswer(name, status, text) { log(name + " " + status + " " + text); }'#13#10 +
    'try { webRequest("news", "https://127.0.0.1:9/"); } catch (error) { log(error.message); }', [])));
  Run := Multi.AddLine('web.lfsproj', Folder);
  Emulator.Process;
  CheckLog('no address on the web without its user', 'web: webRequest: 127.0.0.1:9 is not allowed in the project''s settings: ask for its constant first');
  Settings := Run.Settings;
  try
    Check('it is a setting', (Settings.Count = 2) and (Settings[0].Kind = stSwitch) and
      (Settings[0].Host = '127.0.0.1:9') and (Settings[0].Title = 'May reach 127.0.0.1:9 on the web'));
    Settings.Find('WEB').Value := 'true';
    Settings.Find('HOOK').Value := 'https://127.0.0.1:9/secret';
    Settings.Save;
    Log.Clear;
    Run.Reload;
  finally
    Settings.Free;
  end;
  i := 0;
  while (Pos('news 0', Log.Text) = 0) and (i < 1000) do
    begin
      LfsDispatchMessages;
      Sleep(10);
      Inc(i);
    end;
  CheckLog('the log does not tell a whole address', 'web: Settings: WEB=true, HOOK=https://127.0.0.1:9/...');
  CheckLog('allowed: it is asked, and the script told that nobody answers', 'web: news 0 it cannot be reached');
  Run.Free;
  FreeAndNil(Multi);
end;

// The servers of an insim.ini: what their section sets, and the projects' data, which each has of its own
procedure CheckServers;
const
  Config =
    '[Server Here]'#13#10'; nothing of its own'#13#10 +
    '[Server One]'#13#10'Address=10.0.0.1'#13#10'Port=1001'#13#10'AdminPassword=secret'#13#10'Host=True'#13#10 +
    'IName=Mine'#13#10'Flags=[AF_ISF_MCI]'#13#10'UpdateRate=urRealtime'#13#10'LfsFolder=C:\Some LFS'#13#10 +
    '[Server Two and a half]'#13#10'Address=10.0.0.2'#13#10 +
    '[Server  Spaced ]'#13#10'Address=10.0.0.3'#13#10 +
    '[Server a\b]'#13#10'Port=1'#13#10'[Server ..]'#13#10'Port=1'#13#10'[Other]'#13#10'Port=1'#13#10;
  Script =
    'const PRICE = 1; // setting: A price'#13#10 +
    'log("price " + PRICE + " kept " + loadData("kept") + " layouts " + loadLayout("own")?.length + " " + ' +
    'loadLayout("all")?.length);'#13#10 +
    'saveData("kept", "of " + PRICE);'#13#10;
var
  InSim, Copied: TLfsInSim;
  Names: TStringList;
  Settings: TLfsUISettings;
  Run: TLfsUIProjectRun;
  Data: string;
  Named: boolean;

  function Now: string;
  begin
    with InSim do
      Result := Format('%s:%d %s %s', [Address, Port, string(AdminPassword), BoolToStr(Host, true)]);
  end;

  function Refused(const Name: string): string;
  begin
    Result := '';
    try
      InSim.Server := Name;
    except
      on E: Exception do Result := E.Message;
    end;
  end;

  // A layout file with so many objects
  function Layout(Count: Integer): AnsiString;
  var
    Objects: TLfsUILayoutObjects;
    i: Integer;
  begin
    SetLength(Objects, Count);
    for i := 0 to Count - 1 do
      Objects[i] := LfsObjectAt(i, 0, 0);
    Result := LfsUILayoutWrite(Objects);
  end;

  // The servers Old of the file named New, | between the names; what the file has then, | for each end of a line
  procedure Change(const Old, New: string);
  var
    OldNames, NewNames: TStringList;
  begin
    OldNames := TStringList.Create;
    NewNames := TStringList.Create;
    try
      OldNames.Text := StringReplace(Old, '|', #13#10, [rfReplaceAll]) + #13#10;
      NewNames.Text := StringReplace(New, '|', #13#10, [rfReplaceAll]) + #13#10;
      InSim.ChangeServers(OldNames, NewNames);
    finally
      NewNames.Free;
      OldNames.Free;
    end;
  end;

  function InFile: string;
  begin
    Result := StringReplace(string(LfsFileBytes(Folder + 'insim.ini')), #13#10, '|', [rfReplaceAll]);
  end;

  procedure Changed(const Old, New, Wanted: string);
  begin
    Change(Old, New);
    Check('servers ' + Old + ' made ' + New, InFile = Wanted, InFile);
  end;

  procedure CheckWrong(const Old, New: string);
  var
    Before, Told: string;
  begin
    Before := InFile;
    Told := '';
    try
      Change(Old, New);
    except
      on E: Exception do Told := E.Message;
    end;
    Check('servers ' + New + ' refused', (Pos('needs a name of its own', Told) > 0) and (InFile = Before), Told);
  end;

  // The project run once for a server, its line of the log
  procedure RunFor(const Server, Wanted: string);
  begin
    Multi.Projects.Clear;
    InSim1.Server := Server;
    Run := Multi.AddLine('srv.lfsproj', Folder);
    Log.Clear;
    Multi.Connect;
    Emulator.Process;
    CheckLog('data of server "' + Server + '"', 'srv: ' + Wanted);
    Multi.Disconnect;
  end;

begin
  LfsWriteFile(Folder + 'insim.ini', AnsiString(Config));
  InSim := TLfsInSim.Create(nil);
  Copied := TLfsInSim.Create(nil);
  Names := TStringList.Create;
  try
    InSim.IName := 'Program';
    InSim.Flags := [AF_ISF_LOCAL, AF_ISF_CON];
    InSim.UpdateRate := urLow;
    InSim.OnError := Log.Error;
    InSim.ConfigFile := Folder + 'insim.ini';
    InSim.GetServers(Names);
    Check('the servers of the file', Names.CommaText = 'Here,One,"Two and a half",Spaced,a\b,..', Names.CommaText);
    InSim.ReadConfigFile;
    Check('without a choice the first one, without an address this computer', (InSim.Server = 'Here') and
      (InSim.DataName = 'Here') and InSim.FromLfs and (Now = ':29999  False'), InSim.Server + ' ' + Now);
    Check('keys it has not: what the program gave', (InSim.IName = 'Program') and (InSim.UpdateRate = urLow) and
      (InSim.Flags = [AF_ISF_LOCAL, AF_ISF_CON]));
    InSim.Server := ' one ';
    Check('another one: its name as the file has it', (InSim.Server = 'One') and (InSim.DataName = 'One'), InSim.Server);
    InSim.ReadConfigFile;
    Check('... its keys', (Now = '10.0.0.1:1001 secret True') and not InSim.FromLfs, Now);
    Check('... all of them', (InSim.IName = 'Mine') and (InSim.Flags = [AF_ISF_MCI]) and (InSim.UpdateRate = urRealtime) and
      (InSim.LfsFolder = 'C:\Some LFS'));
    InSim.WriteConfigKey('Host', '');
    InSim.WriteConfigKey('IName', 'Other');
    InSim.ReadConfigFile;
    Check('keys written, an empty one taken away', (Now = '10.0.0.1:1001 secret False') and
      (InSim.IName = 'Other'), Now + ' ' + InSim.IName);
    Copied.Assign(InSim);
    Copied.Server := 'Two and a half';
    Copied.ReadConfigFile;
    Check('a copy with another server', (Copied.Address = '10.0.0.2') and (Copied.IName = 'Program') and (InSim.Port = 1001) and
      (InSim.IName = 'Other'));
    InSim.Server := 'Two and a half';
    InSim.ReadConfigFile;
    Check('the next one has nothing of it', (Now = '10.0.0.2:29999  False') and
      (InSim.DataName = 'Two and a half') and (InSim.IName = 'Program') and (InSim.UpdateRate = urLow) and
      (InSim.LfsFolder = '') and (InSim.Flags = [AF_ISF_LOCAL, AF_ISF_CON]), Now);
    InSim.Server := 'Spaced';
    InSim.ReadConfigFile;
    Check('an address alone, spaces around the name', Now = '10.0.0.3:29999  False', Now);
    InSim.WriteConfigKey('Port', '1003');
    InSim.ReadConfigFile;
    Check('... written into the same section', Now = '10.0.0.3:1003  False', Now);
    Check('one that is not there', Pos('has no server "Three" ([Server Three]); it has: Here, One', Refused('Three')) > 0,
      Refused('Three'));
    Check('no folder''s name', (Pos('cannot be used', Refused('a\b')) > 0) and (Pos('cannot be used', Refused('..')) > 0));
    Check('the one there was stays', InSim.Server = 'Spaced', InSim.Server);
    Log.Clear;
    InSim.RestoreServer('Gone');
    Check('one chosen earlier that is gone: the first one, without a word', (InSim.Server = 'Here') and (Log.Count = 0),
      Log.Text);
    InSim.Server := 'One';
    InSim.ReadConfigFile;
    LfsWriteFile(Folder + 'insim.ini', AnsiString('[Server Here]'#13#10'Host=True'#13#10));
    Log.Clear;
    InSim.ReadConfigFile;
    Check('its section gone meanwhile: never another server', (Pos('[Server One] any more', Log.Text) > 0) and
      (InSim.Address = '10.0.0.1'), Log.Text + Now);
    LfsWriteFile(Folder + 'insim.ini', AnsiString('[InSim]'#13#10'FromLfs=False'#13#10'Address=10.0.0.9'#13#10));
    Log.Clear;
    InSim.Server := '';
    InSim.ReadConfigFile;
    InSim.ReadConfigFile;
    Check('a file without servers: this computer', (InSim.Server = 'Local') and
      InSim.FromLfs, InSim.Server + ' ' + Now);
    Check('the old section is told, once', (Log.Count = 1) and (Pos('[InSim] is not read any more', Log.Text) > 0), Log.Text);
    Changed('Local|', 'Mine|Far', '[InSim]|FromLfs=False|Address=10.0.0.9||[Server Mine]||[Server Far]|');
    LfsWriteFile(Folder + 'insim.ini', AnsiString('; head'#13#10#13#10'[Server A]'#13#10'; of A'#13#10'Port=1'#13#10 +
      '[Other]'#13#10'x=1'#13#10'[Server  B ]'#13#10'Port=2'#13#10'[server C]'#13#10'Port=3'));
    Changed('A|B|C', 'A|B|C', '; head||[Server A]|; of A|Port=1|[Other]|x=1|[Server  B ]|Port=2|[server C]|Port=3');
    Changed('A|B|C', 'B|A|C', '; head||[Server B]|; of A|Port=1|[Other]|x=1|[Server A]|Port=2|[server C]|Port=3');
    Changed('B|A|C|', 'B||D|A', '; head||[Server B]|; of A|Port=1|[Other]|x=1|[Server D]|Port=3||[Server A]|');
    InSim.Server := 'D';
    InSim.WriteConfigKey('Port', '4');
    InSim.ReadConfigFile;
    Check('... and read again', InSim.Port = 4, Now);
    CheckWrong('B|D|A', 'B|D|d');
    CheckWrong('B|D|A', 'B|a/b|A');
    CheckWrong('B|D|A', 'B|a]|A');
    CheckWrong('B|D|A', 'B|..|A');
    CheckWrong('B|D', 'B|a');
    Changed('B|D', 'E|D', StringReplace(InFile, '[Server B]', '[Server E]', []));
    Changed('E|', '|', StringReplace(InFile, '[Server E]|; of A|Port=1|', '', []));
    LfsWriteFile(Folder + 'insim.ini', AnsiString('[Server A]'#13#10));
    try
      InSim.WriteConfigKey('Host', 'True');
      Check('no key for a server renamed meanwhile', false, InFile);
    except
      on E: Exception do
        Check('no key for a server renamed meanwhile', (Pos('has no [Server D] any more', E.Message) > 0) and
          (InFile = '[Server A]|'), E.Message + ' ' + InFile);
    end;
    DeleteFile(Folder + 'insim.ini');
    InSim.Server := '';
    Check('without the file: this computer, no file made', (InSim.DataName = 'Local') and (InFile = '') and
      not FileExists(Folder + 'insim.ini'), InSim.DataName);
    InSim.WriteConfigKey('Address', '10.0.0.8');
    InSim.WriteConfigKey('Host', 'True');
    InSim.ReadConfigFile;
    Check('the file made by its first key', (InSim.Address = '10.0.0.8') and InSim.Host, InFile);
    DeleteFile(Folder + 'insim.ini');
    InSim.ReadConfigFile;
    Check('the file gone: as one without servers, nothing of before', InSim.FromLfs and not InSim.Host, Now);
    InSim.WriteConfigKey('Host', 'True');
    Check('a key makes its section', Pos('[Server Local]'#13#10'Host=True',
      string(LfsFileBytes(Folder + 'insim.ini'))) > 0, string(LfsFileBytes(Folder + 'insim.ini')));
    LfsWriteFile(Folder + 'other.ini', AnsiString('[Server Else]'#13#10'Address=10.0.0.7'#13#10));
    Check('no other file named: the same one', not InSim.UseConfigFile('') and (InSim.Server = 'Local'), InSim.Server);
    try
      InSim.UseConfigFile(Folder + 'gone.ini');
      Check('a file that is not there', false);
    except
      on E: Exception do
        Check('a file that is not there', (Pos(Folder + 'gone.ini', E.Message) > 0) and
          (InSim.ConfigFileName = Folder + 'insim.ini') and (InSim.Server = 'Local'), E.Message);
    end;
    Named := InSim.UseConfigFile(Folder + 'other.ini');
    InSim.ReadConfigFile;
    Check('another file: its first server', Named and (InSim.DataName = 'Else') and (InSim.Address = '10.0.0.7'), Now);
    DeleteFile(Folder + 'other.ini');
  finally
    Names.Free;
    Copied.Free;
    InSim.Free;
  end;
  LfsWriteFile(Folder + 'insim.ini', AnsiString(Config));

  LfsWriteFile(Folder + 'srv.lfsproj', AnsiString(StringReplace(StringReplace(Project, '%N', 'srv', [rfReplaceAll]),
    '%S', Script, [])));
  Data := LfsUIDataFolder(Folder + 'srv.lfsproj');
  Check('a server''s data', LfsUIDataFolder(Folder + 'srv.lfsproj', 'One') = Data + 'One\', Data);
  ForceDirectories(Data + 'One');
  LfsWriteFile(Data + 'all.lyt', Layout(1));
  LfsWriteFile(Data + 'own.lyt', Layout(1));
  LfsWriteFile(Data + 'One\own.lyt', Layout(2));
  Multi := TLfsUIMultiProjectRunner.Create(nil);
  Multi.InSim := InSim1;
  Multi.Race := Race;
  Multi.OnLog := Log.Line;
  InSim1.ConfigFile := Folder + 'insim.ini';
  RunFor('Here', 'price 1 kept  layouts 1 1');
  RunFor('One', 'price 1 kept  layouts 2 1');
  Settings := Run.Settings;
  try
    Settings.Find('PRICE').Value := '9';
    Settings.Save;
  finally
    Settings.Free;
  end;
  RunFor('One', 'price 9 kept of 1 layouts 2 1');
  RunFor('Two and a half', 'price 1 kept  layouts 1 1');
  RunFor('', 'price 1 kept of 1 layouts 1 1');
  RunFor('One', 'price 9 kept of 9 layouts 2 1');
  Multi.Projects.Clear;
  InSim1.Server := 'Here';
  InSim1.ConfigFile := '';
  FreeAndNil(Multi);
  LfsDeleteDataFolder(Data + 'Here\');
  LfsDeleteDataFolder(Data + 'One\');
  LfsDeleteDataFolder(Data + 'Two and a half\');
  LfsDeleteDataFolder(Data);
end;

// Layout files: the kinds of an LFS before 0.8, and what is none
procedure CheckLayouts;

  function Named(const Info: ObjectInfo): string;
  var
    Color: string;
  begin
    Result := LfsUIObjectName(Info, Color);
    Result := Trim(Color + ' ' + Result);
  end;

  function Refused(const Bytes: AnsiString): string;
  begin
    Result := '';
    try
      LfsUILayoutRead(Bytes);
    except
      on E: Exception do Result := E.Message;
    end;
  end;

const
  Small = 12; // where the file has its small revision, from 1
  Old: array[0..7] of Byte = (20, 23, 43, 77, 91, 139, 161, 169);
  News = 'red cone,blue cone,yellow pointerCone,markerURight,distance250,white post,keepRight,speed50';
var
  Objects: TLfsUILayoutObjects;
  Bytes, Other: AnsiString;
  Names: string;
  i: Integer;
begin
  SetLength(Objects, Length(Old));
  for i := 0 to High(Old) do
    begin
      Objects[i] := LfsObjectAt(i, 0, 0);
      Objects[i].Index := Old[i];
    end;
  Bytes := LfsUILayoutWrite(Objects);
  Bytes[Small] := AnsiChar(8);
  Names := '';
  Objects := LfsUILayoutRead(Bytes);
  for i := 0 to High(Objects) do
    Names := Names + ',' + Named(Objects[i]);
  Check('the kinds of an older LFS', Copy(Names, 2, MaxInt) = News, Names);
  Bytes[Small] := AnsiChar(10);
  Objects := LfsUILayoutRead(Bytes);
  Check('not those of 0.8', Objects[1].Index = 23, IntToStr(Objects[1].Index));
  Check('a file cut short', Pos('end is missing', Refused(Copy(Bytes, 1, Length(Bytes) - 1))) > 0);
  Check('another file', Pos('no layout', Refused('something else')) > 0);
  Check('an empty one', Pos('no layout', Refused('')) > 0);
  Bytes[Small] := AnsiChar(1);
  Check('one too old', Pos('save it again', Refused(Bytes)) > 0);
  Other := Bytes;
  Other[Small - 4] := AnsiChar(253);
  Check('one of a newer LFS', Pos('newer LFS', Refused(Other)) > 0);
end;

// The InSim freed while they run, then another one in its place
procedure CheckInSimFreed;
begin
  Multi := TLfsUIMultiProjectRunner.Create(nil);
  Multi.InSim := InSim1;
  Multi.AddLine('two.lfsproj', Folder);
  TLfsUIProjectRun(Multi.Projects.Add).Enabled := false;
  Multi.SaveList(Folder + 'saved.lfsrun');
  Check('one without a file is not written', LfsFileText(Folder + 'saved.lfsrun') = Folder + 'two.lfsproj'#13#10);
  Multi.Connect;
  Emulator.Process;
  CheckShown('it runs', 'hud of two');
  FreeAndNil(InSim1);
  Check('without its InSim it ends', not Multi.Connected and not Multi.Waiting and (Multi.Projects.Running = 0));
  InSim1 := TLfsInSim.Create(nil);
  InSim1.Address := '127.0.0.1';
  Emulator.InSim := InSim1;
  Multi.InSim := InSim1;
  Check('on another one it connects', Multi.Connect);
  Emulator.Process;
  CheckShown('... and runs', 'hud of two');
end;

var
  Temp: array[0..MAX_PATH] of Char;
begin
  CoInitialize(nil);
  GetTempPath(MAX_PATH, Temp);
  Folder := Temp + Format('LfsMultiTest%d\', [GetCurrentProcessId]);
  ForceDirectories(Folder);
  Log := TLog.Create;
  InSim1 := TLfsInSim.Create(nil);
  InSim1.Address := '127.0.0.1';
  Race := TLfsRace.Create(nil);
  OutGauge := TLfsOutGauge.Create(nil);
  OutSim := TLfsOutSim.Create(nil);
  Emulator := TLfsEmulator.Create(nil);
  Multi := TLfsUIMultiProjectRunner.Create(nil);
  try
    InSim1.Flags := [AF_ISF_LOCAL, AF_ISF_MCI, AF_ISF_CON, AF_ISF_OBH, AF_ISF_HLV];
    InSim1.UpdateRate := urLow;
    InSim1.Prefix := '!';
    Race.InSim := InSim1;
    Emulator.Drivers.OwnCircuit := true;
    Emulator.InSim := InSim1;
    Emulator.OutGauge := OutGauge;
    Emulator.OutSim := OutSim;
    Emulator.Active := true;
    Multi.InSim := InSim1;
    Multi.Race := Race;
    Multi.OutGauge := OutGauge;
    Multi.OutSim := OutSim;
    Multi.OnLog := Log.Line;
    CheckIDs;
    CheckRun;
    CheckTimers;
    CheckList;
    CheckSettings;
    CheckServers;
    CheckLayouts;
    CheckInSimFreed;
  finally

  Multi.Free;
    Emulator.Free;
    OutSim.Free;
    OutGauge.Free;
    Race.Free;
    InSim1.Free;
    Log.Free;
    LfsDeleteDataFolder(Folder + 'one.data\');
    LfsDeleteDataFolder(Folder + 'two.data\');
    LfsDeleteDataFolder(Folder + 'set.data\');
    LfsDeleteDataFolder(Folder);
  end;
  Writeln(Failures, ' failed');
  ExitCode := Failures;
end.
