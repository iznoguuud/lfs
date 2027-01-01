{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

program LfsMultiTest;

// Tests of TLfsUIProjectRunner: projects with the same button IDs, made here in a folder of %TEMP%, run at once
// over the LFS Emulator. Prints PASS / FAIL per check; the exit code is the number of failures.
// dcc32 -U..\Source LfsMultiTest.dpr; LfsJs.dll and LfsSqlite.dll beside the program

{$APPTYPE CONSOLE}

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, ExtCtrls, Contnrs, Math, ZLib, ActiveX, InSim, LfsTypes, LfsClock, LfsConfig, LfsCommands, LfsGame, LfsRace, LfsTrack, LfsRaceMap, LfsOutSim, LfsUI,
  LfsUIProject, LfsUISessions, LfsUISettings, LfsUIObjects, LfsUIDrawing, LfsUIProjectRunner, LfsGameEmulator,
  LfsUIProjectTester, LfsSqlite, LfsJs, LfsJsDebugger, LfsUIPacketFields, LfsUIRecording, LfsGameRecorder,
  LfsUIIncident, LfsGamePlayer, LfsTimeline, LfsScreenView, LfsLogView, LfsSplitPanel, LfsRadar, LfsRace3D, LfsUIDesigner, LfsUIInspector, LfsUITreeView, LfsUIScriptEdit, LfsUIDraw,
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
    'function onChat(ucid, plid, name, text) { if (text.endsWith("colours")) log("chat of " + text.length); }'#10 +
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
    '<element type="text" id="201" left="40" top="0" width="40" height="8" bstyle="32" text="{units} of %N"/>' +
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
    // A replay's line, but for its totals
    procedure Change(Sender: TObject);
    // Another component on Emulator, which lets nobody join
    procedure Refuse(const Packet);
    // What left a game: a packet's name, with the subtype of those that have one
    procedure Sent(Sender: TObject; const Packet; Len: Integer);
    // The dashboard and the physics a game gives
    procedure Gauges(Sender: TObject; const Gauges: OutGaugePack);
    procedure Physics(Sender: TObject; const Physics: TLfsOutSimData);
    // CheckTimers' script stopped at a breakpoint
    procedure Paused(Sender: TObject; Reason: TLfsJsPauseReason; Line: Integer; const Text: string);
  end;

  // A program that shows screens without a script: its form has a method an action names
  TShop = class(TComponent)
    procedure Started(Sender: TObject; Session: TLfsUISession);
    procedure Ended(Sender: TObject; Session: TLfsUISession);
    procedure Shown(Sender: TObject; Session: TLfsUISession; Screen: TLfsUIScreen);
    procedure Hidden(Sender: TObject; Session: TLfsUISession; Screen: TLfsUIScreen);
    procedure Clicked(Sender: TObject; Session: TLfsUISession; Button: TLfsButton; CFlags: Byte);
    procedure Typed(Sender: TObject; Session: TLfsUISession; Button: TLfsButton; const Text: string);
    procedure Asked(Sender: TObject; Session: TLfsUISession; const Name: string; var Value: string; var Found: boolean);
    procedure Commanded(Sender: TObject; Session: TLfsUISession; const Command, Params: string; var Handled: boolean);
  published
    procedure Buy(Sender: TLfsButton; UCID, CFlags: Byte);
    procedure Pay(Sender: TLfsButton; UCID: Byte; const Text: string);
  end;

  // Freed between a game and its runner, which have the same owner: tells whether the runner has let go of the game
  TBetween = class(TComponent)
  private
    FRunner: TLfsUIProjectRunner;
  public
    destructor Destroy; override;
  end;

var
  Folder: string;
  Race: TLfsRace;
  Emulator: TLfsGameEmulator;
  Multi: TLfsUIProjectRunner;
  Group: TLfsUIProjectGroup; // its projects
  Log: TLog;
  Changes: Integer;

destructor TBetween.Destroy;
begin
  Check('a game that goes with its form is let go by the runner', FRunner.Game = nil);
  inherited;
end;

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
    Emulator.Commands.AnswerJoin(IS_NPL(Packet).UCID, false);
end;

procedure TLog.Sent(Sender: TObject; const Packet; Len: Integer);
var
  Bytes: TLfsBuffer absolute Packet;
begin
  Add(ISP_NAMES[Bytes[1]] + iif(Bytes[1] in [ISP_TINY, ISP_SMALL], ' ' + IntToStr(Bytes[3]), ''));
end;

procedure TLog.Gauges(Sender: TObject; const Gauges: OutGaugePack);
begin
  Add(Format('gear %d', [Gauges.Gear]));
end;

procedure TLog.Physics(Sender: TObject; const Physics: TLfsOutSimData);
begin
  Add(Format('physics %x', [Physics.Opts]));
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
    if TLfsShownButton(Emulator.Buttons[i]).Text = Text then
      begin
        Result := TLfsShownButton(Emulator.Buttons[i]).ClickID;
        exit;
      end;
  Result := -1;
end;

// Why the button ClickID of the project Run cannot be clicked, or typed in; '' when it can
function ClickRefused(Run, ClickID: Integer; Typed: boolean = false): string;
begin
  Result := '';
  try
    if Typed then Multi.TypeIn(Multi.Runs[Run], ClickID, 'x') else Multi.Click(Multi.Runs[Run], ClickID);
  except
    on E: Exception do Result := E.Message;
  end;
end;

procedure CheckShown(const Name, Text: string; Shown: boolean = true);
begin
  Check(Name, (ButtonOf(Text) >= 0) = Shown, Text);
end;

procedure MakeEmulator;
begin
  Emulator := TLfsGameEmulator.Create(nil);
  Emulator.Flags := [AF_ISF_LOCAL, AF_ISF_CON, AF_ISF_OBH, AF_ISF_HLV];
  Emulator.UpdateRate := urLow;
  Emulator.Prefix := '!';
  Emulator.Drivers.OwnCircuit := true;
  Race.Game := Emulator;
end;

// Multi on the program's one connection
procedure MakeMulti;
begin
  Group.Free;
  Group := TLfsUIProjectGroup.Create(nil);
  Group.OnLog := Log.Line;
  Multi := TLfsUIProjectRunner.Create(nil);
  Multi.Runnable := Group;
  Multi.Game := Emulator;
  Multi.Race := Race;
  Multi.OnLog := Log.Line;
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
  A, B: TLfsGame;
  Own: Byte;
begin
  IDs := TLfsButtonIDs.Create(10, 12);
  A := TLfsGame.Create(nil);
  B := TLfsGame.Create(nil);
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
  Group.Add(MakeProject('one', 50, 'Bad'));
  Group.AddLine('"' + MakeProject('two', 200, 'Worse') + '" move=0,8');
  Check('two projects', (Group.ProjectCount = 2) and (Group[1].Title = 'two') and
    (Group[1].OverlayMove = '0,8') and Multi.ReadProjects and (Multi.RunCount = 2) and Multi.Runs[1].IsOpen and
    (Multi.Runs[1].Project = Group[1]));
  Group.Add(Folder + 'ONE.lfsproj');
  Group.Add(Folder + 'none.lfsproj');
  Log.Clear;
  Multi.ReadProjects;
  Check('the same one again runs once', not Multi.Runs[2].IsOpen and (Pos('Named twice', Log[0]) = 1), Log.CommaText);
  Check('one that is not there', not Multi.Runs[3].IsOpen and (Multi.RunFor(Group[3]) = Multi.Runs[3]));
  Group[3].Free;
  Group[2].Free;
  Check('... both taken out', (Group.ProjectCount = 2) and (Multi.RunCount = 2));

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

  Log.Clear;
  Multi.Click(Multi.Runs[1], 200);
  CheckLog('a click by the program, by the project''s own number', 'two: hit 200');
  CheckLog('... alone', 'one: hit 200', 0);
  Multi.TypeIn(Multi.Runs[0], 2, 'xyz');
  CheckLog('... a text typed', 'one: hit 2xyz');
  Check('... not in one to click', ClickRefused(0, 1, true) = 'Button 1 is not one to type in', ClickRefused(0, 1, true));
  Check('... one to type in is not clicked', ClickRefused(0, 2) = 'Button 2 is one to type in', ClickRefused(0, 2));
  Check('... nor a text', ClickRefused(0, 201) = 'Button 201 is not one to click', ClickRefused(0, 201));
  Check('... nor what the other project''s menu closed', ClickRefused(1, 1) = 'Button 1 is not shown', ClickRefused(1, 1));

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
  Multi.Runs[0].Restart;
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
  Multi.Runs[1].Restart;
  CheckLog('... and finds as its script loads', 'two: bank {"of":"one"}');
  Multi.Runs[0].Restart;
  CheckLog('it stays when the one that set it is loaded again', 'one: bank {"of":"one"}');

  Command('/i db');
  Multi.Runs[0].Restart;
  Command('/i db');
  CheckLog('a database each', 'one: rows 2');
  CheckLog('... of its own', 'two: rows 2');

  Log.Clear;
  Group[0].Free;
  Emulator.Process;
  PassUntil('two: one shares bank null');
  CheckLog('a project closed takes its values along', 'two: one shares bank null');
  CheckShown('... its buttons', 'hud of one', false);
  CheckShown('... its menu too', 'menu of one', false);
  CheckShown('the other''s stay', 'hud of two');
  Check('the car updates at the program''s own rate, not slower as the other one wants them',
    Emulator.CarUpdateInterval = LfsInSimUpdateRateMs[Emulator.UpdateRate], IntToStr(Emulator.CarUpdateInterval));
  for i := 1 to 10 do
    Emulator.CarUpdate([LfsEmulatorCar(2, i, 0, 50)]);
  Command('/i count');
  CheckLog('... which has every second one', 'two: updates 5');
  Log.Clear;
  Emulator.Gauges(Gauges);
  Emulator.Process;
  CheckLog('the other has the gauges still', 'two: gear 3');

  Log.Clear;
  Group.Add(MakeProject('three', 100, '-'));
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
  Group[0].Free;
  Joins(5, 'Worse');
  Check('nobody is asked: the driver is let in', Emulator.InRace(5));

  Emulator.Close;
  Emulator.Process;
  CheckLog('LFS ended', 'three: Disconnected from LFS');
  Check('not connected any more', not Multi.Connected and not Emulator.Active);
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
  Run: TLfsUIProjectRun;
begin
  Group.Clear;
  Group.Add(WriteProject('ticks', Ticks));
  Group.Add(WriteProject('other', Other));
  Group[1].Enabled := false;
  Multi.ReadProjects;
  Run := Multi.Runs[0];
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
  Run.Debugger.OnPause := Log.Paused;
  Run.Debugger.SetBreakpoints([PauseLine, TimerLine], ['', '']);
  Run.Debugger.Enabled := true;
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
  Run.Debugger.Enabled := false;
  Command('/i pause');
  PassUntil('ticks: waited for it');
  CheckLog('... and new ones do', 'ticks: waited for it');

  // Of two projects, each with its own
  Log.Clear;
  Group[1].Enabled := true;
  LfsDispatchMessages;
  Emulator.Process;
  CheckLog('one that joins later is told the track', 'other: track BL1');
  Command('/i clear');
  PassUntil('other: tick 3');
  CheckLog('another project''s timer of the same number runs on', 'other: tick 3');
  Group[1].Enabled := false;
  Log.Clear;
  Pass(100);
  Check('switched off: no more', Log.Count = 0, Log.CommaText);
  Group[1].Enabled := true;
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

// A game with WatchOnly: what leaves it, and what the log tells of the rest
procedure CheckWatchOnly;
const
  Script =
    'setCarUpdateInterval(70);'#10 +
    'function onJoinRequest(ucid, name) { log("asked about " + name); return name !== "Eve"; }'#10 +
    'function onLap(plid) { log("lap of " + driverName(plid)); }'#10 +
    'function onCommand(ucid, name) {'#10 +
    '  if (name !== "all") return;'#10 +
    '  sendCommand("/kick bob"); sendMessage(255, "hello"); sendMessage(7, "^1you"); show(255, "Menu");'#10 +
    '  setLights("main", "red1"); setLights("main", "red2"); viewCar(1); placeObject("cone", 1, 2);'#10 +
    '  moveCar(1, 5, 5, 0); sendPacket("TINY", { SubT: 5 }); log("tried all");'#10 +
    '}'#10;
var
  Gate, Copied: TLfsBaseGame;
  Game: TLfsGame;
  Repeats: TLfsRepeats;
  Packet: TLfsBuffer;
  Kind, Sub, i: Integer;
  Refusal: string;
begin
  // Every packet there is, by itself
  Gate := TLfsBaseGame.Create(nil);
  Copied := TLfsBaseGame.Create(nil);
  try
    Gate.OnSent := Log.Sent;
    Gate.WatchOnly := true;
    Gate.Flags := [AF_ISF_LOCAL, AF_ISF_REQ_JOIN];
    Log.Clear;
    Gate.Active := true;
    CheckLog('watch only: the greeting goes out', 'ISI');
    Check('... without join requests', Gate.AskedFlags = [AF_ISF_LOCAL]);
    Log.Clear;
    for Kind := ISP_NONE + 1 to ISP_SET do
      for Sub := 0 to iif(Kind in [ISP_TINY, ISP_SMALL], 40, 0) do
        begin
          FillChar(Packet, SizeOf(Packet), 0);
          Packet[3] := Sub;
          Gate.Send(Kind, Packet, 16);
        end;
    Check('... and only questions', (Log.Count = 43) and (Log.IndexOf('ISI') = 0) and (Log.IndexOf('SMALL 7') > 0) and
      (Log.IndexOf('SMALL 11') > 0) and (Log.IndexOf('TINY 13') > 0) and (Log.IndexOf('TINY 5') < 0), Log.CommaText);
    Copied.Assign(Gate);
    Check('a stand-in does not take it over', not Copied.WatchOnly and (Copied.Flags = Gate.Flags));
  finally
    Copied.Free;
    Gate.Free;
  end;

  Repeats := TLfsRepeats.Create(1000);
  try
    Check('a line that goes on is told once', not Repeats.Again('a', 0) and Repeats.Again('a', 900) and
      Repeats.Again('a', 1800) and not Repeats.Again('b', 1800));
    Check('... again once it has stopped', not Repeats.Again('a', 2800) and Repeats.Again('a', 2900));
    Repeats.Clear;
    Check('... and after a new start', not Repeats.Again('a', 2901));
  finally
    Repeats.Free;
  end;
  Repeats := TLfsRepeats.Create(1000, true);
  try
    Check('... or from the first time on', not Repeats.Again('a', 0) and Repeats.Again('a', 900) and
      not Repeats.Again('a', 1000) and Repeats.Again('a', 1900));
    for i := 1 to 2000 do
      Repeats.Again(IntToStr(i), 1900);
    Check('... of very many the last ones', Repeats.Again('2000', 1900) and not Repeats.Again('a', 1900));
  finally
    Repeats.Free;
  end;

  LfsWriteFile(Folder + 'watch.ini', '[Server A]'#13#10'WatchOnly=True'#13#10'[Server B]'#13#10'Host=True'#13#10);
  Game := TLfsGame.Create(nil);
  try
    Game.ConfigFile := Folder + 'watch.ini';
    Game.Server := 'A';
    Game.ReadConfigFile;
    Check('kept for a server', Game.WatchOnly);
    Game.Server := 'B';
    Game.ReadConfigFile;
    Check('... another one has it not', not Game.WatchOnly and Game.Host);
  finally
    Game.Free;
  end;

  Multi.Disconnect;
  Group.Clear;
  Group.Add(WriteProject('eyes', Script));
  Emulator.Host := true;
  Emulator.WatchOnly := true;
  Log.Clear;
  Multi.Connect;
  Emulator.AddConnection(0, '', 'Host');
  Emulator.AddConnection(7, 'bob', 'Bob', true);
  Emulator.AddPlayer(1, 7, 'Bob', 'XFG');
  Emulator.Process;
  Check('told before anything runs', (Pos('Watch only: ', Log[1]) = 1) and (Pos('Connected', Log[2]) = 1), Log.CommaText);
  CheckLog('its screens once', 'eyes: Not sent: its screens (told once)');
  Check('... LFS has none', Emulator.Buttons.Count = 0);
  Check('the car updates as asked', Emulator.CarUpdateInterval = 70, IntToStr(Emulator.CarUpdateInterval));
  CheckLog('asked as a car joins', 'eyes: asked about Bob');
  Joins(3, 'Eve');
  CheckLog('... a no is told', 'eyes: Not sent: Eve is kept out of the race');
  Check('... and does nothing', Emulator.InRace(3));
  Emulator.CarUpdate([LfsEmulatorCar(1, 0, 0, 50)]);
  Emulator.Lap(1, 60000, 60000, 1);
  Emulator.Process;
  CheckLog('the script follows the race', 'eyes: lap of Bob');
  Emulator.TypeLine('/i all', 7);
  Emulator.Process;
  CheckLog('nothing stops the script', 'eyes: tried all');
  CheckLog('a command', 'eyes: Not sent: /kick bob');
  CheckLog('a message to all', 'eyes: Not sent: to all: hello');
  CheckLog('... to one, by the name, without colours', 'eyes: Not sent: to Bob: you');
  CheckLog('the lights once', 'eyes: Not sent: start lights (told once)');
  CheckLog('the camera', 'eyes: Not sent: the car to look at (told once)');
  CheckLog('an object', 'eyes: Not sent: objects on the track');
  CheckLog('a car', 'eyes: Not sent: a car put somewhere else');
  CheckLog('a packet of its own', 'eyes: Not sent: TINY');
  Check('LFS got nothing of it', (Emulator.Messages.Count = 0) and (Emulator.Buttons.Count = 0) and
    (Emulator.ObjectCount = 0), Emulator.Messages.CommaText);
  Emulator.TypeLine('/i run');
  Emulator.Process;
  CheckLog('/i run answers in the log alone', '1 eyes: running');
  Check('... not in LFS', Emulator.Messages.Count = 0, Emulator.Messages.CommaText);
  Refusal := '';
  try
    Multi.TypeLine('/restart');
  except
    on E: Exception do Refusal := E.Message;
  end;
  Check('a line typed at the program is refused', Pos('Watch only', Refusal) = 1, Refusal);
  Multi.TypeLine('/i all');
  CheckLog('... a command of the projects is not', 'eyes: Connection 0: command all');
  CheckLog('what comes again at once is told once', 'eyes: tried all');
  CheckLog('... of what is not sent too', 'eyes: Not sent: /kick bob');
  Multi.Disconnect;

  // For real, in the next run
  Emulator.WatchOnly := false;
  Log.Clear;
  Multi.Connect;
  Emulator.AddConnection(0, '', 'Host');
  Emulator.AddConnection(7, 'bob', 'Bob', true);
  Emulator.TypeLine('/i all', 7);
  Emulator.TypeLine('/i all', 7);
  Emulator.Process;
  CheckLog('... for real each time', 'eyes: tried all', 2);
  Check('switched off: LFS gets it', (Emulator.Messages.IndexOf('/kick bob') >= 0) and
    (Emulator.Messages.IndexOf('7: ^1you') >= 0) and (Emulator.Buttons.Count > 0), Emulator.Messages.CommaText);
  Check('... and nothing is told as not sent', Pos('Not sent', Log.Text) = 0, Log.CommaText);
  Multi.Disconnect;
  Group.Clear;
  Emulator.Host := false;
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
      Multi.Runs[0].Restart;
    end;
end;

// A line typed at the program itself (the console's)
procedure CheckTyped;
var
  Runs: TLfsTextRuns;
  Chat: IS_MSO;

  function Refused(const Text: string; ProjectsOnly: boolean = false): string;
  begin
    Result := '';
    try
      Multi.TypeLine(Text, ProjectsOnly);
    except
      on E: Exception do Result := E.Message;
    end;
  end;

begin
  Check('typed without LFS', Refused('/i two') = 'Not connected to LFS', Refused('/i two'));
  Emulator.Host := true;
  Multi.Connect;
  Emulator.Process;
  Log.Clear;
  Emulator.Messages.Clear;
  Multi.TypeLine('/i count');
  CheckLog('a command typed at the program: each project has it', 'two: updates 0');
  CheckLog('... the other too', 'three: updates 0');
  Multi.TypeLine('  !run ');
  CheckLog('the runner''s own, by the prefix', '1 two: running');
  Multi.TypeLine('/restart');
  Check('one of LFS', Emulator.Messages.IndexOf('/restart') >= 0, Emulator.Messages.CommaText);
  Multi.TypeLine('hello');
  Check('a line of the chat', Emulator.Messages.IndexOf('hello') >= 0, Emulator.Messages.CommaText);
  Emulator.Messages.Clear;
  Check('the projects'' commands alone: one of LFS', Pos('Only a command', Refused('/restart', true)) = 1, Refused('/restart', true));
  Check('... a line of the chat', Pos('Only a command', Refused('hello', true)) = 1, Refused('hello', true));
  Check('... LFS got neither', Emulator.Messages.Count = 0, Emulator.Messages.CommaText);
  Check('... one of theirs', Refused('!count', true) = '', Refused('!count', true));
  Multi.TypeLine('   ');
  Check('no line is nothing', Emulator.Messages.IndexOf('') < 0, Emulator.Messages.CommaText);
  Check('too long', Refused(StringOfChar('x', 64)) = 'LFS takes 63 characters at most', Refused(StringOfChar('x', 64)));
  Check('... the longest', Refused(StringOfChar('x', 63)) = '', Refused(StringOfChar('x', 63)));
  Log.Clear;
  Emulator.AddConnection(7, 'bob', 'Bob', true);
  Emulator.TypeLine('who is there?', 7);
  Emulator.Process;
  CheckLog('what is said then is in the log', '^7Bob ^7: ^8who is there?');
  Pass(5100);
  Emulator.TypeLine('nobody', 7);
  Emulator.Process;
  CheckLog('... for some seconds', '^7Bob ^7: ^8nobody', 0);
  Multi.LogMessages := true;
  Emulator.TypeLine('anybody', 7);
  Emulator.Process;
  CheckLog('LogMessages: at any time', '^7Bob ^7: ^8anybody');
  Log.Clear;
  Multi.TypeLine('/i count');
  Emulator.TypeLine('and now', 7);
  Emulator.Process;
  CheckLog('... once behind a line typed too', '^7Bob ^7: ^8and now');
  CheckLog('... and what a project answers to it', 'two: updates 0');
  Emulator.TypeLine('^1red ^8and ^^ plain', 7);
  Emulator.Process;
  CheckLog('... with its colours', '^7Bob ^7: ^8^1red ^8and ^^ plain');
  Runs := LfsLogRuns('Bob : ^1red ^8and ^^ plain', lkMessage);
  Check('the runs of such a line', (Length(Runs) = 3) and (Runs[0].Color = -1) and (Runs[1].Color = 1) and
    (Runs[1].Text = 'red ') and (Runs[2].Color = -1) and (Runs[2].Text = 'and ^ plain'), IntToStr(Length(Runs)));
  Check('... as it is read', LfsLogText('Bob : ^1red ^8and ^^ plain', lkMessage) = 'Bob : red and ^ plain');
  Check('LFS is asked for the colours', (AF_ISF_MSO_COLS in Emulator.AskedFlags) and not (AF_ISF_MSO_COLS in Emulator.Flags));
  Log.Clear;
  Emulator.TypeLine('^1with ^8colours', 7);
  Emulator.Process;
  CheckLog('a project gets the text without them', 'two: chat of 12');
  Emulator.Flags := Emulator.Flags + [AF_ISF_MSO_COLS];
  Emulator.TypeLine('^1with ^8colours', 7);
  Emulator.Process;
  CheckLog('... with them by the Flags', 'two: chat of 16');
  Emulator.Flags := Emulator.Flags - [AF_ISF_MSO_COLS];
  FillChar(Chat, SizeOf(Chat), 0);
  Chat.TextStart := LfsSetStr(Chat.Msg, '^1Bo^7b ^8: ');
  LfsSetStr(Chat.Msg, '^1Bo^7b ^8: ^2hi ^^1');
  Emulator.SetHeader(ISP_MSO, Chat, SizeOf(Chat));
  Chat := Emulator.PlainMessage(Chat);
  Check('the message then', (LfsStr(Chat.Msg) = 'Bob : hi ^^1') and (LfsChatText(Chat) = 'hi ^^1') and
    (Emulator.PacketLength(Chat) = 24), Format('%s, %d, %d', [LfsStr(Chat.Msg), Chat.TextStart, Emulator.PacketLength(Chat)]));
  Check('a letter of another alphabet stays, and what is behind ^9', LfsDropColors('^3^G'#$C1'^9x^v') = '^G'#$C1'x^v',
    LfsDropColors('^3^G'#$C1'^9x^v'));
  Runs := LfsLogRuns('a script''s ^1', lkPlain);
  Check('any other line has none', (Length(Runs) = 1) and (Runs[0].Text = 'a script''s ^1') and
    (LfsLogText(Runs[0].Text, lkPlain) = Runs[0].Text), IntToStr(Length(Runs)));
  Multi.LogMessages := false;
  Multi.Disconnect;
  Emulator.RemoveConnection(7);
  Emulator.Host := false;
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
  Emulator.Host := true;
  Multi.Connect;
  Emulator.AddConnection(7, 'bob', 'Bob', true);
  Emulator.Process;
  Emulator.Messages.Clear;
  Emulator.TypeLine('/i run three off', 7);
  Emulator.Process;
  CheckShown('a player may not', 'hud of three');
  Check('... and is told', Emulator.Messages.CommaText = '"7: /i run is for admins"', Emulator.Messages.CommaText);
  Emulator.Messages.Clear;
  Emulator.TypeLine('/i run units mph', 7);
  Emulator.Process;
  Check('... but have their own units', Emulator.Messages.CommaText = '"7: Your speeds are in mph"', Emulator.Messages.CommaText);
  CheckShown('... in every project', 'mph of two');
  CheckShown('... the others too', 'mph of three');
  CheckShown('... the host has km/h', 'km/h of two');
  Emulator.TypeLine('/i run units km/h', 7);
  Emulator.Process;
  CheckShown('... and back', 'mph of two', false);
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
  Emulator.Host := false;
end;

// The fields a script has of a packet take as many bytes as its record
procedure CheckPacketFields;

  procedure Size(Kind: Byte; Expected: Integer);
  begin
    Check('fields of ' + ISP_NAMES[Kind], LfsUIPacketFieldsSize(Kind) = Expected,
      Format('%d, not %d', [LfsUIPacketFieldsSize(Kind), Expected]));
  end;

begin
  Size(ISP_VER, SizeOf(IS_VER));
  Size(ISP_TINY, SizeOf(IS_TINY));
  Size(ISP_SMALL, SizeOf(IS_SMALL));
  Size(ISP_STA, SizeOf(IS_STA));
  Size(ISP_SCH, SizeOf(IS_SCH));
  Size(ISP_SFP, SizeOf(IS_SFP));
  Size(ISP_SCC, SizeOf(IS_SCC));
  Size(ISP_CPP, SizeOf(IS_CPP));
  Size(ISP_ISM, SizeOf(IS_ISM));
  Size(ISP_MSO, SizeOf(IS_MSO));
  Size(ISP_III, SizeOf(IS_III));
  Size(ISP_MST, SizeOf(IS_MST));
  Size(ISP_MTC, SizeOf(IS_MTC));
  Size(ISP_MOD, SizeOf(IS_MOD));
  Size(ISP_VTN, SizeOf(IS_VTN));
  Size(ISP_RST, SizeOf(IS_RST));
  Size(ISP_NCN, SizeOf(IS_NCN));
  Size(ISP_CNL, SizeOf(IS_CNL));
  Size(ISP_CPR, SizeOf(IS_CPR));
  Size(ISP_NPL, SizeOf(IS_NPL));
  Size(ISP_PLP, SizeOf(IS_PLP));
  Size(ISP_PLL, SizeOf(IS_PLL));
  Size(ISP_LAP, SizeOf(IS_LAP));
  Size(ISP_SPX, SizeOf(IS_SPX));
  Size(ISP_PIT, SizeOf(IS_PIT));
  Size(ISP_PSF, SizeOf(IS_PSF));
  Size(ISP_PLA, SizeOf(IS_PLA));
  Size(ISP_CCH, SizeOf(IS_CCH));
  Size(ISP_PEN, SizeOf(IS_PEN));
  Size(ISP_TOC, SizeOf(IS_TOC));
  Size(ISP_FLG, SizeOf(IS_FLG));
  Size(ISP_PFL, SizeOf(IS_PFL));
  Size(ISP_FIN, SizeOf(IS_FIN));
  Size(ISP_RES, SizeOf(IS_RES));
  Size(ISP_REO, SizeOf(IS_REO));
  Size(ISP_MSX, SizeOf(IS_MSX));
  Size(ISP_MSL, SizeOf(IS_MSL));
  Size(ISP_CRS, SizeOf(IS_CRS));
  Size(ISP_BFN, SizeOf(IS_BFN));
  Size(ISP_AXI, SizeOf(IS_AXI));
  Size(ISP_AXO, SizeOf(IS_AXO));
  Size(ISP_BTN, SizeOf(IS_BTN) + 240);
  Size(ISP_BTC, SizeOf(IS_BTC));
  Size(ISP_BTT, SizeOf(IS_BTT));
  Size(ISP_RIP, SizeOf(IS_RIP));
  Size(ISP_SSH, SizeOf(IS_SSH));
  Size(ISP_CON, SizeOf(IS_CON));
  Size(ISP_OBH, SizeOf(IS_OBH));
  Size(ISP_HLV, SizeOf(IS_HLV));
  Size(ISP_PLC, SizeOf(IS_PLC));
  Size(ISP_AXM, SizeOf(IS_AXM));
  Size(ISP_ACR, SizeOf(IS_ACR));
  Size(ISP_HCP, SizeOf(IS_HCP));
  Size(ISP_NCI, SizeOf(IS_NCI));
  Size(ISP_JRR, SizeOf(IS_JRR));
  Size(ISP_UCO, SizeOf(IS_UCO));
  Size(ISP_OCO, SizeOf(IS_OCO));
  Size(ISP_TTC, SizeOf(IS_TTC));
  Size(ISP_SLC, SizeOf(IS_SLC));
  Size(ISP_CSC, SizeOf(IS_CSC));
  Size(ISP_CIM, SizeOf(IS_CIM));
  Size(ISP_MAL, SizeOf(IS_MAL));
  Size(ISP_PLH, SizeOf(IS_PLH));
  Size(ISP_IPB, SizeOf(IS_IPB));
  Size(ISP_AIC, SizeOf(IS_AIC));
  Size(ISP_AII, SizeOf(IS_AII));
  Size(ISP_SET, SizeOf(IS_SET));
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
  Group[0].Enabled := false;
  Check('one that ends leaves the other its camera', Emulator.IsFreeCamera(Camera) and
    (Camera.Pos.X = 100 * 65536), IntToStr(Camera.Pos.X));
  Check('... and its lights', Emulator.Lights = 1, IntToStr(Emulator.Lights));
  Check('... and its objects', (Emulator.ObjectCount = 3) and (Emulator.Objects[0].Y = 100 * 16),
    IntToStr(Emulator.ObjectCount));
  Group[1].Enabled := false;
  Check('the last one gives LFS its camera back', not Emulator.IsFreeCamera(Camera));
  Check('... and its lights', Emulator.Lights = -1, IntToStr(Emulator.Lights));
  Group[0].Enabled := true;
  Group[1].Enabled := true;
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
  Group[0].Enabled := false;
  Check('it ends: the car is let go', Emulator.AiInput(9, CS_STOP_CONTROL) >= 0);
  Check('... and the other still told of it', Emulator.AiInput(9, CS_REPEAT_AI_INFO) = 10,
    IntToStr(Emulator.AiInput(9, CS_REPEAT_AI_INFO)));
  Command('/i drivethree');
  Check('now the other can', Throttle = 100, IntToStr(Throttle));
  Group[0].Enabled := true;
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
  Group[1].Enabled := false;
  Multi.Connect;
  Emulator.Process;
  Log.Clear;
  Emulator.Close;
  Emulator.Process;
  Check('LFS is gone: it waits', Multi.Waiting and not Multi.Connected and
    (Multi.Runs[0].State = 'waiting for LFS'), Multi.Runs[0].State);
  CheckLog('... told', 'The connection to LFS is lost. Trying again until it is back');
  Group[1].Enabled := true;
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
  Other: TLfsUI;
begin
  Group.Clear;
  Group.Clear;
  Group.AddLine('two.lfsproj', Folder);
  Group.AddLine('three.lfsproj', Folder);
  Log.Clear;
  Multi.Connect;
  Emulator.Process;
  CheckLog('HUDs over each other', 'three: its HUDs cover those of two. move=0,4 shows them below');
  CheckCommand;
  CheckTyped;
  Group[1].OverlayMove := '0,4';
  Log.Clear;
  CheckOnce;
  CheckLog('not any more', 'three: its HUDs cover those of two. move=0,4 shows them below', 0);
  CheckAiCar;
  CheckAgain;
  Group.Clear;

  // As a form file sets them: read as they are connected
  Group.Add(Folder + 'two.lfsproj');
  Group.Add(Folder + 'none.lfsproj');
  Group[0].OverlayMove := '2,2';
  Check('set, not read yet', (not Multi.Runs[0].IsOpen) and (Group[0].Title = 'two'));
  Log.Clear;
  Check('read by Connect', Multi.Connect and Multi.Runs[0].IsOpen and (Group[0].OverlayMove = '2,2') and
    not Multi.Runs[1].IsOpen and (Multi.Runs[1].State = 'cannot be read'));
  CheckLog('one that is not there is told', 'none: Project not found: ' + Folder + 'none.lfsproj');
  Emulator.Process;
  CheckShown('the other runs', 'hud of two');
  Group[1].FileName := Folder + 'three.lfsproj';
  LfsDispatchMessages;
  Emulator.Process;
  CheckShown('another file while connected: it runs', 'hud of three');
  Group.Clear;
  Emulator.Process;
  Check('all closed, still connected', Multi.Connected and (Emulator.Buttons.Count = 0));
  Multi.Disconnect;
  Group.AddLine('three.lfsproj run=0', Folder);
  Log.Clear;
  Check('none is on: it connects all the same', Multi.Connect and (Multi.RunningCount = 0));
  Emulator.Process;
  Check('... and it is told', (Log.Count = 1) and (Pos('Connected to LFS ', Log[0]) = 1), Log.CommaText);
  Group[0].Enabled := true;
  Emulator.Process;
  CheckShown('... and one switched on then runs', 'hud of three');
  Multi.Disconnect;
  Group.Clear;

  LfsWriteFile(Folder + 'all.lfsgroup', AnsiString('# both'#13#10'one.lfsproj run=0'#13#10#13#10 +
    '  two.lfsproj  move=4,0'#13#10 + Folder + 'three.lfsproj'#13#10'none.lfsproj move=x'#13#10));
  Log.Clear;
  Group.AddList(Folder + 'all.lfsgroup');
  Check('the projects of a list', (Group.ProjectCount = 4) and (Group[1].OverlayMove = '4,0') and
    not Group[0].Enabled and Group[1].Enabled, IntToStr(Group.ProjectCount));
  Check('a wrong place is told', (Log.Count = 1) and (Pos('"x"', Log[0]) > 0) and (Group[3].OverlayMove = ''),
    Log.CommaText);
  Group[0].OverlayMove := '0,8';
  Group.SaveList(Folder + 'saved.lfsgroup');
  Check('the list written', LfsFileText(Folder + 'saved.lfsgroup') = Folder + 'one.lfsproj move=0,8 run=0'#13#10 +
    Folder + 'two.lfsproj move=4,0'#13#10 + Folder + 'three.lfsproj'#13#10 + Folder + 'none.lfsproj'#13#10);
  Check('its text is the file''s', Group.ListText = LfsFileText(Folder + 'saved.lfsgroup'), Group.ListText);
  Group[1].Enabled := false;
  Check('... and another one once something is changed', Group.ListText <> LfsFileText(Folder + 'saved.lfsgroup'));
  Group[1].Enabled := true;
  Check('a list by its name', TLfsUIProjectGroup.IsList('my evening.LFSGROUP') and not TLfsUIProjectGroup.IsList('one.lfsproj'));
  Check('there is one to run', Multi.ReadProjects);
  CheckLog('one of it not there', 'none: Project not found: ' + Folder + 'none.lfsproj');
  Group.AddList(Folder + 'nothing.lfsgroup');
  CheckLog('no list', 'List not found: ' + Folder + 'nothing.lfsgroup');

  Other := TLfsUI.Create(nil);
  Other.OnPacket := Log.Refuse;
  Other.Game := Emulator;
  Emulator.Flags := Emulator.Flags + [AF_ISF_REQ_JOIN];
  Emulator.Active := true;
  Emulator.Process;
  Joins(6, 'Good');
  Other.Free;
  Check('not connected by it: it takes no part', not Multi.Connected and not Emulator.InRace(6) and
    (Emulator.Buttons.Count = 0));

  Check('connected with them', Multi.Connect);
  Emulator.Process;
  CheckShown('the last one runs', 'hud of three');
  CheckShown('not the one that is off', 'hud of one', false);
  Check('two run', Multi.RunningCount = 2, IntToStr(Multi.RunningCount));
  Changes := 0;
  Multi.OnChange := Log.Change;
  Group[0].Enabled := true;
  LfsDispatchMessages;
  Emulator.Process;
  CheckShown('switched on: it runs', 'hud of one');
  Check('... and is told', Changes > 0);
  Group[2].Enabled := false;
  Emulator.Process;
  CheckShown('switched off: it ends', 'hud of three', false);
  CheckShown('... alone', 'hud of two');
  Check('it stays in the list', (Group.ProjectCount = 4) and (Multi.RunningCount = 2));
  FreeAndNil(Multi);
  Emulator.Process;
  Check('freed while they run: nothing left', (Emulator.Buttons.Count = 0) and not Emulator.Active);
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
    Settings[0].Value := '0280.50';
    Check('a number goes into the script by its digits', Settings[0].Literal = '280.50', Settings[0].Literal);
    Settings[0].Value := '000';
    Settings[1].Value := '00.25';
    Check('... with one zero', (Settings[0].Literal = '0') and (Settings[1].Literal = '0.25'), Settings[0].Literal);
  finally
    Settings.Free;
  end;
  Settings := TLfsUISettings.Create('const LOW = -5; // setting: Below 0 [-10 to 10]');
  try
    Settings[0].Value := '-07.5';
    Check('... below 0', Settings[0].Literal = '-7.5', Settings[0].Literal);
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
  MakeMulti;
  Run := Multi.RunFor(Group.AddLine('set.lfsproj', Folder));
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
  Run.Project.FileName := 'gone.lfsproj';
  Check('none of a project that cannot be read', (Run.SettingCount = 0) and (Run.ChosenCount = 0));

  // An address on the web, here one of this computer where nobody listens
  LfsWriteFile(Folder + 'web.lfsproj', AnsiString(StringReplace(StringReplace(Project, '%N', 'web', [rfReplaceAll]),
    '%S', 'const WEB = false; // web: 127.0.0.1:9'#13#10 +
    'const HOOK = ""; // setting: Where to'#13#10 +
    'const KEY = ""; // secret: The key'#13#10 +
    'function onWebAnswer(name, status, text) { log(name + " " + status + " " + text); }'#13#10 +
    'try { webRequest("news", "https://127.0.0.1:9/"); } catch (error) { log(error.message); }', [])));
  Run := Multi.RunFor(Group.AddLine('web.lfsproj', Folder));
  Emulator.Process;
  CheckLog('no address on the web without its user', 'web: webRequest: 127.0.0.1:9 is not allowed in the project''s settings: ask for its constant first');
  Settings := Run.Settings;
  try
    Check('it is a setting', (Settings.Count = 3) and (Settings[0].Kind = stSwitch) and
      Settings[2].Secret and (Settings[2].Title = 'The key') and not Settings[1].Secret and
      (Settings[0].Host = '127.0.0.1:9') and (Settings[0].Title = 'May reach 127.0.0.1:9 on the web'));
    Settings.Find('WEB').Value := 'true';
    Settings.Find('HOOK').Value := 'https://127.0.0.1:9/secret';
    Settings.Find('KEY').Value := 'abc123';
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
  CheckLog('the log does not tell a whole address', 'web: Settings: WEB=true, HOOK=https://127.0.0.1:9/..., KEY=(not shown)');
  Check('... nor a secret', Pos('abc123', Log.Text) = 0);
  CheckLog('allowed: it is asked, and the script told that nobody answers', 'web: news 0 it cannot be reached');
  Run.Project.Free;
  FreeAndNil(Multi);
end;

const
  // Of the projects whose settings are changed from inside LFS
  SettingsScript =
    'const PRICE = 150; // setting: Price of a tow, $ [0 to 1000]'#13#10 +
    'const TELL = true; // setting: Tell everybody'#13#10 +
    'const LEVEL = "easy"; // setting: How hard [easy, very hard]'#13#10 +
    'const WORDS = ""; // setting: Words nobody may say at all in the chat, with commas between them, as many as you like'#13#10 +
    'const HOOK = ""; // setting: Where to'#13#10 +
    'const KEY = ""; // secret: The key'#13#10 +
    'const WEB = false; // web: example.com'#13#10 +
    'const N1 = 1; // setting: One'#13#10'const N2 = 2; // setting: Two'#13#10'const N3 = 3; // setting: Three'#13#10 +
    'const N4 = 4; // setting: Four'#13#10'const N5 = 5; // setting: Five'#13#10'const N6 = 6; // setting: Six'#13#10 +
    'log("has " + [PRICE, TELL, LEVEL, WORDS].join("|"));'#13#10 +
    'function onRaceStart(kind) { log("start " + kind + " " + PRICE); }'#13#10 +
    'function onRaceEnd() { log("end " + PRICE); }'#13#10 +
    'function onCommand(ucid, name) {'#13#10 +
    '  if (name === "mine") show(ucid, "Menu");'#13#10 +
    '  if (name === "open") showSettings(ucid);'#13#10 +
    '  if (name === "nobody") { showSettings(-1); showSettings(200); }'#13#10 +
    '}'#13#10;

// What the project has chosen, as its file has it
function ChosenOf(const Name: string): string;
var
  Settings: TLfsUISettings;
begin
  Settings := LfsUIProjectSettings(Folder + Name + '.lfsproj', Emulator.DataName);
  try
    Result := Settings.Chosen;
  finally
    Settings.Free;
  end;
end;

// Multi with a project of SettingsScript, nothing chosen in it, and no race
procedure MakeSettingsMulti;
begin
  MakeMulti;
  LfsDeleteFolder(LfsUIDataFolder(Folder + 'set.lfsproj'));
  Group.Add(WriteProject('set', SettingsScript));
  Emulator.EndRace;
end;

// Time for what is loaded once no script runs: several steps of Windows' timers, on a busy computer too
procedure Settle;
begin
  Pass(120);
  Emulator.Process;
end;

// Settings asked for and changed by /i run, typed in LFS and at the program
procedure CheckSettingCommands;
var
  FileName: string;
  Settings: TLfsUISettings;

  // Text typed behind /i run; Told is the log's line for it, Has the script's, loaded with it ('': not loaded)
  procedure Types(const Name, Text, Told, Has: string);
  begin
    Log.Clear;
    Command('/i run ' + Text);
    CheckLog(Name, Told);
    if Has = '' then Check('... nothing is loaded', Log.IndexOf('set: Script loaded') < 0, Log.CommaText)
    else CheckLog('... and the script has it', 'set: has ' + Has);
  end;

begin
  MakeSettingsMulti;
  Group.Add(WriteProject('set up', SettingsScript));
  FileName := LfsUISettingsFile(LfsUIDataFolder(Folder + 'set.lfsproj', Emulator.DataName));
  Multi.Connect;
  Emulator.Process;
  Emulator.Messages.Clear;
  Types('a setting told', 'set price', 'set: PRICE is "150". Price of a tow, $ (0 to 1000)', '');
  Check('... in LFS in two lines', (Emulator.Messages.Count = 2) and (Emulator.Messages[0] = 'set: PRICE is "150"') and
    (Emulator.Messages[1] = 'Price of a tow, $ (0 to 1000)'), Emulator.Messages.CommaText);
  Types('... changed', 'set price 300', 'set: PRICE is "300" now, before "150"', '300|true|easy|');
  Check('... kept in its file', ChosenOf('set') = 'PRICE=300', ChosenOf('set'));
  Check('... and counted', Multi.Runs[0].SettingsText = '13, 1 changed', Multi.Runs[0].SettingsText);
  Types('... told with the project''s own', '1 PRICE', 'set: PRICE is "300", in the project "150". Price of a tow, $ (0 to 1000)', '');
  Types('the same again', 'set PRICE 300.0', 'set: PRICE is "300" already', '');
  Types('out of its range', 'set PRICE 5000', 'set: PRICE can be 0 to 1000, not "5000"', '');
  Types('no number', 'set PRICE many', 'set: PRICE can be 0 to 1000, not "many"', '');
  Types('no such setting', 'set PRIZE 5', 'set has no setting PRIZE', '');
  Types('... told', 'set PRIZE', 'set has no setting PRIZE', '');
  Types('a switch', 'set tell OFF', 'set: TELL is "false" now, before "true"', '300|false|easy|');
  Types('... yes', 'set tell yes', 'set: TELL is "true" now, before "false"', '300|true|easy|');
  Types('... else', 'set tell perhaps', 'set: TELL can be true or false, not "perhaps"', '');
  Types('a choice of two words, in any case', 'set LEVEL Very HARD', 'set: LEVEL is "very hard" now, before "easy"', '300|true|very hard|');
  Types('a text', 'set WORDS bad*, very bad', 'set: WORDS is "bad*, very bad" now, before ""', '300|true|very hard|bad*, very bad');
  Types('a text in quotes', 'set WORDS "see you later"', 'set: WORDS is "see you later" now, before "bad*, very bad"',
    '300|true|very hard|see you later');
  Types('... an empty one', 'set WORDS ""', 'set: WORDS is "" now, before "see you later"', '300|true|very hard|');
  Types('the word default as a text', 'set WORDS "default"', 'set: WORDS is "default" now, before ""', '300|true|very hard|default');
  Types('the project''s own', 'set WORDS default', 'set: WORDS is "" now, before "default"', '300|true|very hard|');
  Types('... of a choice', 'set LEVEL Default', 'set: LEVEL is "easy" now, before "very hard"', '300|true|easy|');
  Types('letters of another alphabet', 'set WORDS ' + LfsToText(LfsFromWide(WideString(#$039A#$03B1#$03BB#$03AE))),
    'set: WORDS is "' + LfsFromWide(WideString(#$039A#$03B1#$03BB#$03AE)) + '" now, before ""', '300|true|easy|' +
    LfsFromWide(WideString(#$039A#$03B1#$03BB#$03AE)));
  // As LFS sends a ^ that was typed
  Types('a colour', 'set WORDS ^1red', 'set: WORDS is "^1red" now, before "' +
    LfsFromWide(WideString(#$039A#$03B1#$03BB#$03AE)) + '"', '300|true|easy|red');
  Check('... kept, and told as it was typed', (Pos('WORDS=^1red', ChosenOf('set')) > 0) and
    (Pos('WORDS is "^^1red" now', Emulator.Messages.Text) > 0), Emulator.Messages.CommaText);
  Types('... back', 'set WORDS default', 'set: WORDS is "" now, before "^1red"', '300|true|easy|');
  Types('an address on the web: only its host is told', 'set HOOK https://example.com/secret',
    'set: HOOK is "https://example.com/..." now, before ""', '300|true|easy|');
  Check('... nowhere else', Pos('/secret', Log.Text + Emulator.Messages.Text) = 0, Log.Text);
  Command('/i run set HOOK default');

  Types('a key is not told', 'set KEY', 'set: KEY is a key or an address on the web: it is told and changed only at the computer this runs on', '');
  Types('... nor changed', 'set KEY abc', 'set: KEY is a key or an address on the web: it is told and changed only at the computer this runs on', '');
  Types('nor what it may reach on the web', 'set WEB true', 'set: WEB is a key or an address on the web: it is told and changed only at the computer this runs on', '');
  Check('... and both are as they were', ChosenOf('set') = 'PRICE=300', ChosenOf('set'));

  // Another program changed the file meanwhile: a change here leaves that
  LfsWriteFile(FileName, AnsiString('PRICE=400'#13#10'KEY=abc'#13#10));
  Types('what the file has by then stays', 'set TELL off', 'set: TELL is "false" now, before "true"', '400|false|easy|');
  Check('... the key too', ChosenOf('set') = 'PRICE=400, TELL=false, KEY=(not shown)', ChosenOf('set'));

  // The window has them open as an admin changes one in LFS
  Settings := Multi.Runs[0].Settings;
  try
    Command('/i run set PRICE 450');
    Settings.Find('LEVEL').Value := 'very hard';
    Settings.Find('TELL').Value := Settings.Find('TELL').Own;
    Settings.Save;
    Check('two change them at once: each has only what they changed', ChosenOf('set') = 'PRICE=450, LEVEL=very hard, KEY=(not shown)',
      ChosenOf('set'));
    Settings.Find('LEVEL').Value := 'easy';
    Settings.Save;
    Check('... saved once more', ChosenOf('set') = 'PRICE=450, KEY=(not shown)', ChosenOf('set'));
  finally
    Settings.Free;
  end;
  Command('/i run set PRICE 400');
  Command('/i run set TELL off');

  WriteProject('set', 'const NEW = 1; // setting: A new one'#13#10 + SettingsScript);
  Types('a file newer than the project that runs', 'set new', 'set: NEW is "1". A new one (a number)', '');
  Types('... its new setting changed', 'set NEW 2', 'set: NEW is "2" now, before "1"', '400|false|easy|');
  Command('/i run set NEW default');
  WriteProject('set', SettingsScript);
  Command('/i run set reload');

  Log.Clear;
  Command('/i run set up PRICE 7');
  CheckLog('a name with a space: the longest one', 'set up: PRICE is "7" now, before "150"');
  Command('/i run 2 PRICE 8');
  CheckLog('... its number', 'set up: PRICE is "8" now, before "7"');
  Command('/i run set up off');
  CheckLog('... off', '2 set up: off');
  Log.Clear;
  Command('/i run set up PRICE 9');
  CheckLog('one that is off', 'set up: PRICE is "9" now, before "8"');
  Check('... is not loaded', Log.IndexOf('set up: Script loaded') < 0, Log.CommaText);
  Command('/i run set up on');
  CheckLog('... has it as it starts', 'set up: has 9|true|easy|');

  // While a race runs
  Log.Clear;
  Command('/i run set PRICE 500 later');
  CheckLog('later without a race: at once', 'set: has 500|false|easy|');
  Emulator.StartRace;
  Emulator.Process;
  Types('later in a race', 'set PRICE 600 LATER', 'set: PRICE is "600" now, before "500"', '');
  Check('... is told', Emulator.Messages.IndexOf('set: PRICE is "600" now, before "500", from the end of this race on') >= 0,
    Emulator.Messages.CommaText);
  Check('... kept already', ChosenOf('set') = 'PRICE=600, TELL=false, KEY=(not shown)', ChosenOf('set'));
  Log.Clear;
  Command('/i run');
  CheckLog('... and what waits', '1 set: running, its new settings wait for the end of the race');
  CheckLog('... of that project alone', '2 set up: running');
  Log.Clear;
  Emulator.EndRace;
  Emulator.Process;
  CheckLog('the project hears of the end with the old ones', 'set: end 500');
  Settle;
  CheckLog('... and is loaded with the new', 'set: has 600|false|easy|');
  CheckLog('... the other is not', 'set up: Script loaded', 0);
  Emulator.StartRace;
  Emulator.Process;
  Command('/i run set PRICE 700 later');
  Log.Clear;
  Emulator.StartRace;
  Emulator.Process;
  CheckLog('a race that begins without the end of the one before', 'set: start race 700');
  Command('/i run set PRICE 710 later');
  Log.Clear;
  Command('/i run set PRICE 700');
  Command('/i run');
  CheckLog('back to what the script has: nothing waits', '1 set: running');
  CheckLog('... and nothing is loaded', 'set: Script loaded', 0);
  Command('/i run set PRICE 720');
  CheckLog('without later: at once, in a race too', 'set: has 720|false|easy|');
  Emulator.EndRace;
  Emulator.Process;
  Settle;
  Emulator.StartRace(0, 10);
  Emulator.Process;
  Command('/i run set PRICE 730 later');
  Log.Clear;
  Emulator.StartRace;
  Emulator.Process;
  CheckLog('the race behind a qualifying is not its end', 'set: start race 720');
  Emulator.EndRace;
  Emulator.Process;
  Settle;
  CheckLog('... its own is', 'set: has 730|false|easy|');

  // Its file cannot be written
  DeleteFile(FileName);
  ForceDirectories(FileName);
  Log.Clear;
  Command('/i run set TELL on');
  Command('/i run set PRICE 5');
  Check('a file that cannot be written is told', (Pos('set: ', Log.Text) = 1) and (Pos('PRICE is', Log.Text) = 0), Log.Text);
  Check('... and nothing is loaded', Log.IndexOf('set: Script loaded') < 0, Log.CommaText);
  RemoveDir(FileName);

  // At the program itself, where nobody sees a menu
  Log.Clear;
  Multi.TypeLine('/i run set settings');
  Check('the names, for who types at the program', Log.IndexOf('set: 13 settings. PRICE, TELL, LEVEL, WORDS, HOOK, N1, N2, N3, N4, N5, N6') >= 0,
    Log.CommaText);
  Check('... and no menu', ButtonOf('Close') < 0);
  Log.Clear;
  Multi.TypeLine('/i run settings');
  CheckLog('the projects, there', '2 set up: 13 settings, 1 changed');

  // On a server
  Multi.Disconnect;
  Emulator.Host := true;
  Multi.Connect;
  Emulator.AddConnection(7, 'bob', '^1Bob', true);
  Emulator.Process;
  Emulator.Messages.Clear;
  Log.Clear;
  Emulator.TypeLine('/i run set PRICE 11', 7);
  Emulator.TypeLine('/i run set PRICE', 7);
  Emulator.TypeLine('/i run set settings', 7);
  Emulator.Process;
  Check('a player may not', (Emulator.Messages.Count = 3) and (Emulator.Messages[2] = '7: /i run is for admins') and
    (ChosenOf('set') = ''), Emulator.Messages.CommaText);
  Emulator.SetAdmin(7, true);
  Emulator.Messages.Clear;
  Emulator.TypeLine('/i run set PRICE 12', 7);
  Emulator.TypeLine('/i run set PRICE 13', 7);
  Emulator.Process;
  CheckLog('an admin may, and is named in the log', 'set: PRICE is "12" now, before "150" (Bob)');
  CheckLog('... in the order typed', 'set: PRICE is "13" now, before "12" (Bob)');
  Check('... told to them alone', Emulator.Messages.CommaText = '"7: set: PRICE is ""12"" now, before ""150""","7: set: PRICE is ""13"" now, before ""12"""',
    Emulator.Messages.CommaText);
  Command('/i run set PRICE 14');
  CheckLog('the host is named too', 'set: PRICE is "14" now, before "13" (the host)');
  Multi.Disconnect;
  Emulator.RemoveConnection(7);
  Emulator.Host := false;
  FreeAndNil(Multi);
end;

// The menu of the settings in LFS
procedure CheckSettingsMenu;

  // On the screen of UCID; nil for none
  function Shown(const Text: string; UCID: Byte = 0): TLfsShownButton;
  var
    i: Integer;
  begin
    for i := 0 to Emulator.Buttons.Count - 1 do
      begin
        Result := TLfsShownButton(Emulator.Buttons[i]);
        if (Result.UCID = UCID) and (Result.Text = Text) then exit;
      end;
    Result := nil;
  end;

  procedure Clicks(const Text: string; CFlags: Byte = ISB_LMB; UCID: Byte = 0);
  begin
    if Shown(Text, UCID) = nil then
      begin
        Check('there is a button to click: ' + Text, false);
        exit;
      end;
    Emulator.Click(Shown(Text, UCID).ClickID, CFlags, UCID);
    Emulator.Process;
  end;

  // The button with the value of the setting whose title begins so
  function ValueOf(const Title: string; UCID: Byte = 0): TLfsShownButton;
  var
    Place: TLfsShownButton;
    i: Integer;
  begin
    Place := Shown(Title, UCID);
    Result := nil;
    if Place = nil then exit;
    for i := 0 to Emulator.Buttons.Count - 1 do
      begin
        Result := TLfsShownButton(Emulator.Buttons[i]);
        if (Result.UCID = UCID) and (Result.Left > Place.Left) and (Result.Top = Place.Top + 1) then exit;
      end;
    Result := nil;
  end;

  procedure CheckValue(const Name, Title, Expected: string; UCID: Byte = 0);
  begin
    if ValueOf(Title, UCID) = nil then Check(Name, false, 'no ' + Title)
    else Check(Name, ValueOf(Title, UCID).Text = Expected, ValueOf(Title, UCID).Text);
  end;

  procedure ClickValue(const Title: string; CFlags: Byte = ISB_LMB; UCID: Byte = 0);
  begin
    Emulator.Click(ValueOf(Title, UCID).ClickID, CFlags, UCID);
    Emulator.Process;
  end;

  procedure TypeValue(const Title, Text: string);
  begin
    Emulator.TypeIn(ValueOf(Title).ClickID, Text);
    Emulator.Process;
  end;


const
  Price = 'Price of a tow, $ (0 to 1000)';
begin
  MakeSettingsMulti;
  Group.Add(MakeProject('plain', 100, '-'));
  Multi.Connect;
  Emulator.Process;
  Check('no change from before', ChosenOf('set') = '', ChosenOf('set'));

  Command('/i mine');
  CheckShown('a menu of the project', 'menu of set');
  Command('/i run settings');
  CheckShown('the projects'' settings', 'Settings of the projects');
  CheckShown('... each with how many', '13 settings');
  CheckShown('... one without any', 'no settings');
  CheckShown('... in the place of the project''s menu', 'menu of set', false);
  CheckShown('... not of its HUD', 'hud of set');
  Command('/i mine');
  CheckShown('a menu of a project closes it', 'Settings of the projects', false);
  CheckShown('... and is there', 'menu of set');
  Command('/i run settings');
  Clicks('set');
  CheckShown('one of them chosen', 'Settings of set');
  CheckShown('... the first page', '1/2');
  CheckValue('... a value', Price, '150');
  CheckShown('... none that is a key', 'The key', false);
  CheckShown('... nor what is on the web', 'May reach example.com on the web', false);
  CheckShown('... which is told', '13 settings. Keys and web addresses only at the computer this runs on');
  CheckShown('a long title in two lines', 'Words nobody may say at all in the chat, with commas between them, as many');
  CheckShown('... the second', 'as you like');
  CheckShown('an empty text', '-');
  CheckShown('nothing to load yet', 'Load now', false);
  Check('a number is typed, beginning with what it is', ValueOf(Price).InitText and (ValueOf(Price).MaxChars = 95) and
    (ValueOf(Price).Caption = Price), ValueOf(Price).Caption);
  Check('... an empty text with nothing', (ValueOf('Where to').MaxChars = 95) and not ValueOf('Where to').InitText);
  Check('a switch and a choice are clicked', (ValueOf('Tell everybody').TypeIn = 0) and (ValueOf('How hard').TypeIn = 0));
  Clicks('>');
  CheckShown('the next page', '2/2');
  CheckValue('... its last setting', 'Six', '6');
  CheckShown('... not the first', Price, false);
  Check('... with empty rows', ValueOf('Six').Style and ISB_CLICK <> 0);
  Clicks('>');
  CheckShown('... is the last', '2/2');
  Clicks('<');
  Clicks('<');
  CheckShown('back to the first', '1/2');

  Log.Clear;
  ClickValue('Tell everybody');
  CheckValue('a switch clicked', 'Tell everybody', 'false');
  Check('... in another colour', ValueOf('Tell everybody').Color = bcTitle);
  CheckShown('... told', 'set: TELL is "false" now, before "true"');
  CheckLog('... in the log', 'set: TELL is "false" now, before "true"');
  Check('... and kept', ChosenOf('set') = 'TELL=false', ChosenOf('set'));
  ClickValue('How hard');
  CheckValue('a choice clicked: the next', 'How hard', 'very hard');
  ClickValue('How hard');
  CheckValue('... and round', 'How hard', 'easy');
  ClickValue('How hard');
  ClickValue('How hard', ISB_RMB);
  CheckValue('a right click: the project''s own', 'How hard', 'easy');
  TypeValue(Price, '250');
  CheckValue('a number typed', Price, '250');
  TypeValue(Price, '2500');
  CheckValue('... one that does not fit', Price, '250');
  CheckShown('... is told', 'set: PRICE can be 0 to 1000, not "2500"');
  TypeValue('Where to', 'default');
  CheckShown('the project''s own typed', 'set: HOOK is "" already');
  Settle;
  Check('nothing is loaded while the page is open', Log.IndexOf('set: Script loaded') < 0, Log.CommaText);
  CheckShown('... which is told', 'Kept. The project is loaded again with them as you leave this page');
  Check('... and offered', Shown('Load now').Style and ISB_CLICK <> 0);
  Clicks('Load now');
  CheckLog('loaded now', 'set: has 250|false|easy|');
  CheckShown('... no more is waiting', 'Load now', false);
  ClickValue('How hard');
  CheckShown('a click', 'Load now');
  ClickValue('How hard');
  CheckShown('... and back: nothing to load', 'Load now', false);
  CheckShown('... the menu stays', 'Settings of set');
  Log.Clear;
  TypeValue(Price, '260');
  Clicks('Close');
  Settle;
  CheckLog('loaded as the menu closes', 'set: has 260|false|easy|');
  Command('/i run set settings');
  CheckShown('opened by the project''s name', 'Settings of set');
  CheckShown('... with how many are changed', '13 settings, 2 changed. Keys and web addresses only at the computer this runs on');
  Log.Clear;
  TypeValue(Price, 'default');
  Clicks('Projects');
  CheckShown('back to the projects', '13 settings, 1 changed, waiting');
  Settle;
  CheckLog('... loaded then too', 'set: has 150|false|easy|');
  Clicks('set');
  Log.Clear;
  TypeValue(Price, '270');
  Command('/i mine');
  Settle;
  CheckLog('... and as another menu takes its place', 'set: has 270|false|easy|');
  CheckShown('... which was closed by loading it', 'menu of set', false);

  // Texts of any kind
  Command('/i run set settings');
  TypeValue('Where to', 'https://example.com/a/b');
  CheckValue('an address: the host alone', 'Where to', 'https://example.com/...');
  Check('... the dialog begins without it', not ValueOf('Where to').InitText);
  Check('... kept whole', Pos('HOOK=https://example.com/a/b', string(LfsFileBytes(LfsUISettingsFile(LfsUIDataFolder(
    Folder + 'set.lfsproj', Emulator.DataName))))) > 0);
  TypeValue('Where to', '"{user}"');
  CheckValue('braces stay as they are', 'Where to', '{user}');
  TypeValue('Where to', '^1red');
  CheckValue('a colour is no colour there', 'Where to', '^^1red');
  Check('... kept as it was typed', Pos('HOOK=^1red', ChosenOf('set')) > 0, ChosenOf('set'));
  TypeValue('Where to', '');
  CheckValue('a text emptied', 'Where to', '-');
  CheckShown('... as it was: nothing to load', 'Load now', false);
  LfsWriteFile(LfsUISettingsFile(LfsUIDataFolder(Folder + 'set.lfsproj', Emulator.DataName)), AnsiString('HOOK=' + StringOfChar('x', 200)));
  Command('/i run set settings');
  Check('a text longer than LFS''s dialog takes is not typed', ValueOf('Where to').TypeIn = 0);
  CheckValue('... and shown shortened', 'Where to', StringOfChar('x', 95) + '...');
  ClickValue('Where to');
  CheckShown('... which is told', 'HOOK is longer than the 95 characters LFS takes: change it at the computer this runs on');
  ClickValue('Where to', ISB_RMB);
  CheckValue('... but the project''s own can be had', 'Where to', '-');
  Clicks('Close');
  Settle;

  // While a race runs
  Emulator.StartRace;
  Emulator.Process;
  Command('/i run set settings');
  Log.Clear;
  TypeValue(Price, '280');
  CheckShown('in a race', 'Kept. The project is loaded again with them when the race has ended');
  Clicks('Close');
  Settle;
  Check('... closing loads nothing', Log.IndexOf('set: Script loaded') < 0, Log.CommaText);
  Emulator.EndRace;
  Emulator.Process;
  Settle;
  CheckLog('... its end does', 'set: has 280|true|easy|');
  Emulator.StartRace;
  Emulator.Process;
  Command('/i run set settings');
  TypeValue(Price, '290');
  Log.Clear;
  Emulator.EndRace;
  Emulator.Process;
  Settle;
  Check('the race ends with the page open: not under the admin''s hands', Log.IndexOf('set: Script loaded') < 0, Log.CommaText);
  Clicks('Close');
  Settle;
  CheckLog('... but as it is left', 'set: has 290|true|easy|');

  // By a script
  Command('/i open');
  CheckShown('showSettings', 'Settings of the projects');
  Clicks('Close');
  Command('/i nobody');
  CheckShown('... of nobody', 'Settings of the projects', false);

  // What changes under it
  Command('/i run set settings');
  Emulator.Click(ValueOf(Price).ClickID, ISB_LMB, 0);
  Group[0].Free;
  Emulator.Process;
  Settle;
  Command('/i run settings');
  CheckShown('a project gone', 'set', false);
  CheckShown('... the other is there', 'plain');
  Group.Add(Folder + 'set.lfsproj');
  Emulator.Process;
  Command('/i run set settings');
  Emulator.Close;
  Emulator.Process;
  Multi.Disconnect;
  Multi.Connect;
  Emulator.Process;
  Command('/i run set settings');
  CheckShown('after LFS was gone', 'Settings of set');
  Multi.Disconnect;

  // On a server: each their own menu, and LFS asked at every change
  Emulator.Host := true;
  Multi.Connect;
  Emulator.AddConnection(7, 'bob', 'Bob', true);
  Emulator.AddConnection(8, 'ann', 'Ann', true);
  Emulator.Process;
  Emulator.Messages.Clear;
  Emulator.TypeLine('/i open', 7);
  Emulator.Process;
  Check('a script opens it for no player', (Shown('Settings of the projects', 7) = nil) and
    (Emulator.Messages.CommaText = '"7: /i run is for admins"'), Emulator.Messages.CommaText);
  Emulator.SetAdmin(7, true);
  Emulator.SetAdmin(8, true);
  Emulator.TypeLine('/i open', 7);
  Emulator.TypeLine('/i run set settings', 8);
  Emulator.Process;
  Check('two admins, each their own', Assigned(Shown('Settings of the projects', 7)) and Assigned(Shown('Settings of set', 8)));
  Check('... nobody else', Shown('Settings of set', 0) = nil);
  Clicks('set', ISB_LMB, 7);
  Log.Clear;
  Emulator.Click(ValueOf('How hard', 7).ClickID, ISB_LMB, 7);
  Emulator.Click(ValueOf('How hard', 7).ClickID, ISB_LMB, 7);
  Emulator.Click(ValueOf('How hard', 7).ClickID, ISB_LMB, 7);
  Emulator.Process;
  CheckValue('three clicks at once: each counts', 'How hard', 'very hard', 7);
  CheckValue('... and the other one sees it', 'How hard', 'very hard', 8);
  CheckLog('... with who it was', 'set: LEVEL is "very hard" now, before "easy" (Bob)', 2);
  Clicks('Close', ISB_LMB, 8);
  Settle;
  Check('not loaded while one of them is on the page', Log.IndexOf('set: Script loaded') < 0, Log.CommaText);
  Emulator.SetAdmin(7, false);
  Emulator.Messages.Clear;
  Emulator.Click(ValueOf('How hard', 7).ClickID, ISB_LMB, 7);
  Emulator.Process;
  Check('an admin no more: nothing is changed', Pos('LEVEL=very hard', ChosenOf('set')) > 0, ChosenOf('set'));
  Check('... it is told, and the menu gone', (Emulator.Messages.CommaText = '"7: /i run is for admins"') and
    (Shown('Settings of set', 7) = nil), Emulator.Messages.CommaText);
  Settle;
  CheckLog('... what they changed before is loaded', 'set: has 290|true|very hard|');
  Emulator.TypeLine('/i run set settings', 8);
  Emulator.Process;
  Log.Clear;
  Clicks('very hard', ISB_LMB, 8);
  Emulator.RemoveConnection(8);
  Emulator.Process;
  Settle;
  CheckLog('one who leaves the server with it open', 'set: has 290|true|easy|');
  Emulator.AddConnection(8, 'cid', 'Cid', true);
  Emulator.Process;
  Check('... the next of that number has no menu', Shown('Settings of set', 8) = nil);
  Multi.Disconnect;
  Emulator.RemoveConnection(7);
  Emulator.RemoveConnection(8);
  Emulator.Host := false;

  // Without the runner's commands, as in LfsUI Studio
  Multi.Switches := false;
  Multi.Connect;
  Emulator.Process;
  Emulator.Messages.Clear;
  Command('/i open');
  Check('none in a program without them', (Emulator.Messages.CommaText = '"The menu of the settings is there in LfsUI Runner only"') and
    (Shown('Settings of the projects') = nil), Emulator.Messages.CommaText);
  Multi.Switches := true;
  Multi.Disconnect;

  // Beside another program that looks after the server nobody sees a menu
  Emulator.WatchOnly := true;
  Multi.Connect;
  Emulator.Process;
  Log.Clear;
  Command('/i run set settings');
  Check('watching only: the names, in the log', Pos('set: 13 settings, 1 changed. PRICE, TELL', Log.Text) > 0, Log.Text);
  Emulator.WatchOnly := false;
  FreeAndNil(Multi);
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

// The files of LFS's own folder: after the project's, of the same names too, and none where nothing of LFS's counts
procedure CheckLfsFiles;
const
  Script =
    'log("files " + lfsFiles("layout").map((f) => f.file + f.size).sort() + " " + ' +
    '["both", "theirs"].map((name) => loadLayout(name)?.length ?? "none"));'#13#10;
var
  Theirs, Own, FileName: string;
begin
  Theirs := Folder + 'lfs\data\layout\';
  FileName := WriteProject('lyt', Script);
  Own := LfsUIDataFolder(FileName);
  ForceDirectories(Theirs);
  ForceDirectories(Own);
  LfsWriteFile(Theirs + 'both.lyt', Layout(2));
  LfsWriteFile(Theirs + 'theirs.lyt', Layout(3));
  LfsWriteFile(Own + 'both.lyt', Layout(1));
  MakeMulti;
  Emulator.LfsFolder := Folder + 'lfs\';
  Emulator.Drivers.OwnCircuit := false;
  try
    Group.Add(FileName);
    Log.Clear;
    Multi.Connect;
    Emulator.Process;
    CheckLog('the files of LFS''s folder, the project''s before them', 'lyt: files both.lyt20,theirs.lyt36 1,3');
    Emulator.Drivers.OwnCircuit := true;
    Log.Clear;
    Multi.Reload;
    Emulator.Process;
    CheckLog('none of LFS''s in a test', 'lyt: files both.lyt20 1,none');
  finally
    Emulator.Drivers.OwnCircuit := true;
    Emulator.LfsFolder := '';
    FreeAndNil(Multi);
  end;
end;

// The servers of a server.ini: what their section sets, and the projects' data, which each has of its own
procedure CheckServers;
const
  Config =
    '[Server Here]'#13#10'; nothing of its own'#13#10 +
    '[Server One]'#13#10'Address=10.0.0.1'#13#10'Port=1001'#13#10'AdminPassword=secret'#13#10'Host=True'#13#10 +
    'IName=Mine'#13#10'Flags=[AF_ISF_MCI]'#13#10'UpdateRate=urRealtime'#13#10'LfsFolder=C:\Some LFS'#13#10 +
    'AlertAddress=https://example.com/a'#13#10 +
    '[Server Two and a half]'#13#10'Address=10.0.0.2'#13#10 +
    '[Server  Spaced ]'#13#10'Address=10.0.0.3'#13#10 +
    '[Server a\b]'#13#10'Port=1'#13#10'[Server ..]'#13#10'Port=1'#13#10'[Other]'#13#10'Port=1'#13#10;
  Script =
    'const PRICE = 1; // setting: A price'#13#10 +
    'log("price " + PRICE + " kept " + loadData("kept") + " layouts " + loadLayout("own")?.length + " " + ' +
    'loadLayout("all")?.length);'#13#10 +
    'saveData("kept", "of " + PRICE);'#13#10;
var
  Game, Copied: TLfsGame;
  Names: TStringList;
  Settings: TLfsUISettings;
  Run: TLfsUIProjectRun;
  Data: string;
  Named: boolean;

  function Now: string;
  begin
    with Game do
      Result := Format('%s:%d %s %s', [Address, InSimPort, string(AdminPassword), BoolToStr(Host, true)]);
  end;

  function Refused(const Name: string): string;
  begin
    Result := '';
    try
      Game.Server := Name;
    except
      on E: Exception do Result := E.Message;
    end;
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
      Game.ChangeServers(OldNames, NewNames);
    finally
      NewNames.Free;
      OldNames.Free;
    end;
  end;

  function InFile: string;
  begin
    Result := StringReplace(string(LfsFileBytes(Folder + 'server.ini')), #13#10, '|', [rfReplaceAll]);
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
    Group.Clear;
    Game.Server := Server;
    Emulator.DataName := Game.DataName;
    Run := Multi.RunFor(Group.AddLine('srv.lfsproj', Folder));
    Log.Clear;
    Multi.Connect;
    Emulator.Process;
    CheckLog('data of server "' + Server + '"', 'srv: ' + Wanted);
    Multi.Disconnect;
  end;

begin
  LfsWriteFile(Folder + 'server.ini', AnsiString(Config));
  Game := TLfsGame.Create(nil);
  Copied := TLfsGame.Create(nil);
  Names := TStringList.Create;
  try
    Game.IName := 'Program';
    Game.Flags := [AF_ISF_LOCAL, AF_ISF_CON];
    Game.UpdateRate := urLow;
    Game.OnError := Log.Error;
    Game.ConfigFile := Folder + 'server.ini';
    Game.GetServers(Names);
    Check('the servers of the file', Names.CommaText = 'Here,One,"Two and a half",Spaced,a\b,..', Names.CommaText);
    Game.ReadConfigFile;
    Check('without a choice the first one, without an address this computer', (Game.Server = 'Here') and
      (Game.DataName = 'Here') and Game.FromLfs and (Now = ':29999  False'), Game.Server + ' ' + Now);
    Check('keys it has not: what the program gave', (Game.IName = 'Program') and (Game.UpdateRate = urLow) and
      (Game.Flags = [AF_ISF_LOCAL, AF_ISF_CON]));
    Game.Server := ' one ';
    Check('another one: its name as the file has it', (Game.Server = 'One') and (Game.DataName = 'One'), Game.Server);
    Game.ReadConfigFile;
    Check('... its keys', (Now = '10.0.0.1:1001 secret True') and not Game.FromLfs, Now);
    Check('... all of them', (Game.IName = 'Mine') and (Game.Flags = [AF_ISF_MCI]) and (Game.UpdateRate = urRealtime) and
      (Game.LfsFolder = 'C:\Some LFS') and (Game.AlertAddress = 'https://example.com/a'));
    Game.WriteConfigKey('Host', '');
    Game.WriteConfigKey('IName', 'Other');
    Game.ReadConfigFile;
    Check('keys written, an empty one taken away', (Now = '10.0.0.1:1001 secret False') and
      (Game.IName = 'Other'), Now + ' ' + Game.IName);
    Copied.Assign(Game);
    Check('a copy has them too', Copied.AlertAddress = 'https://example.com/a');
    Copied.Server := 'Two and a half';
    Copied.ReadConfigFile;
    Check('a copy with another server', (Copied.Address = '10.0.0.2') and (Copied.IName = 'Program') and (Game.InSimPort = 1001) and
      (Game.IName = 'Other'));
    Game.Server := 'Two and a half';
    Game.ReadConfigFile;
    Check('the next one has nothing of it', (Now = '10.0.0.2:29999  False') and
      (Game.DataName = 'Two and a half') and (Game.IName = 'Program') and (Game.UpdateRate = urLow) and
      (Game.LfsFolder = '') and (Game.AlertAddress = '') and (Game.Flags = [AF_ISF_LOCAL, AF_ISF_CON]), Now);
    Game.Server := 'Spaced';
    Game.ReadConfigFile;
    Check('an address alone, spaces around the name', Now = '10.0.0.3:29999  False', Now);
    Game.WriteConfigKey('Port', '1003');
    Game.ReadConfigFile;
    Check('... written into the same section', Now = '10.0.0.3:1003  False', Now);
    Names.Clear;
    Game.GetServerKeys('Three', Names);
    Check('no keys of one that is not there', Names.Count = 0, Names.CommaText);
    Check('one that is not there', Pos('has no server "Three" ([Server Three]); it has: Here, One', Refused('Three')) > 0,
      Refused('Three'));
    Check('no folder''s name', (Pos('cannot be used', Refused('a\b')) > 0) and (Pos('cannot be used', Refused('..')) > 0));
    Check('the one there was stays', Game.Server = 'Spaced', Game.Server);
    Log.Clear;
    Game.RestoreServer('Gone');
    Check('one chosen earlier that is gone: the first one, without a word', (Game.Server = 'Here') and (Log.Count = 0),
      Log.Text);
    Game.Server := 'One';
    Game.ReadConfigFile;
    LfsWriteFile(Folder + 'server.ini', AnsiString('[Server Here]'#13#10'Host=True'#13#10));
    Log.Clear;
    Game.ReadConfigFile;
    Check('its section gone meanwhile: never another server', (Pos('[Server One] any more', Log.Text) > 0) and
      (Game.Address = '10.0.0.1'), Log.Text + Now);
    LfsWriteFile(Folder + 'server.ini', AnsiString('[InSim]'#13#10'FromLfs=False'#13#10'Address=10.0.0.9'#13#10));
    Log.Clear;
    Game.Server := '';
    Game.ReadConfigFile;
    Game.ReadConfigFile;
    Check('a file without servers: this computer', (Game.Server = 'Local') and
      Game.FromLfs, Game.Server + ' ' + Now);
    Check('the old section is told, once', (Log.Count = 1) and (Pos('[InSim] is not read any more', Log.Text) > 0), Log.Text);
    Changed('Local|', 'Mine|Far', '[InSim]|FromLfs=False|Address=10.0.0.9||[Server Mine]||[Server Far]|');
    LfsWriteFile(Folder + 'server.ini', AnsiString('; head'#13#10#13#10'[Server A]'#13#10'; of A'#13#10'Port=1'#13#10 +
      '[Other]'#13#10'x=1'#13#10'[Server  B ]'#13#10'Port=2'#13#10'[server C]'#13#10'Port=3'));
    Changed('A|B|C', 'A|B|C', '; head||[Server A]|; of A|Port=1|[Other]|x=1|[Server  B ]|Port=2|[server C]|Port=3');
    Changed('A|B|C', 'B|A|C', '; head||[Server B]|; of A|Port=1|[Other]|x=1|[Server A]|Port=2|[server C]|Port=3');
    Changed('B|A|C|', 'B||D|A', '; head||[Server B]|; of A|Port=1|[Other]|x=1|[Server D]|Port=3||[Server A]|');
    Game.Server := 'D';
    Game.WriteConfigKey('Port', '4');
    Game.ReadConfigFile;
    Check('... and read again', Game.InSimPort = 4, Now);
    CheckWrong('B|D|A', 'B|D|d');
    CheckWrong('B|D|A', 'B|a/b|A');
    CheckWrong('B|D|A', 'B|a]|A');
    CheckWrong('B|D|A', 'B|..|A');
    CheckWrong('B|D', 'B|a');
    Changed('B|D', 'E|D', StringReplace(InFile, '[Server B]', '[Server E]', []));
    Changed('E|', '|', StringReplace(InFile, '[Server E]|; of A|Port=1|', '', []));
    // The order: the comments right above a server go with it, those apart and other sections stay
    LfsWriteFile(Folder + 'server.ini', AnsiString('; head'#13#10#13#10'; one'#13#10'; line'#13#10'[Server A]'#13#10'Port=1'#13#10 +
      '[Other]'#13#10'x=1'#13#10'[Server B]'#13#10'Port=2'#13#10#13#10'[Server C]'#13#10'Port=3'));
    Changed('C|A|B', 'C|A|B', '; head||[Server C]|Port=3||[Other]|x=1||; one|; line|[Server A]|Port=1||[Server B]|Port=2||');
    Changed('A|C|B', 'A|C|B', '; head||; one|; line|[Server A]|Port=1||[Other]|x=1||[Server C]|Port=3||[Server B]|Port=2||');
    Changed('|A|C|B', 'New|A|C|', '; head||[Server New]||[Other]|x=1||; one|; line|[Server A]|Port=1||[Server C]|Port=3||');
    Changed('C|A', 'C|A', '; head||[Server New]||[Other]|x=1||[Server C]|Port=3||; one|; line|[Server A]|Port=1||');
    LfsWriteFile(Folder + 'server.ini', AnsiString('[Server A]'#13#10));
    try
      Game.WriteConfigKey('Host', 'True');
      Check('no key for a server renamed meanwhile', false, InFile);
    except
      on E: Exception do
        Check('no key for a server renamed meanwhile', (Pos('has no [Server D] any more', E.Message) > 0) and
          (InFile = '[Server A]|'), E.Message + ' ' + InFile);
    end;
    DeleteFile(Folder + 'server.ini');
    Game.Server := '';
    Check('without the file: this computer, no file made', (Game.DataName = 'Local') and (InFile = '') and
      not FileExists(Folder + 'server.ini'), Game.DataName);
    Game.WriteConfigKey('Address', '10.0.0.8');
    Game.WriteConfigKey('Host', 'True');
    Game.ReadConfigFile;
    Check('the file made by its first key', (Game.Address = '10.0.0.8') and Game.Host, InFile);
    DeleteFile(Folder + 'server.ini');
    Game.ReadConfigFile;
    Check('the file gone: as one without servers, nothing of before', Game.FromLfs and not Game.Host, Now);
    Game.WriteConfigKey('Host', 'True');
    Check('a key makes its section', Pos('[Server Local]'#13#10'Host=True',
      string(LfsFileBytes(Folder + 'server.ini'))) > 0, string(LfsFileBytes(Folder + 'server.ini')));
    LfsWriteFile(Folder + 'other.ini', AnsiString('[Server Else]'#13#10'Address=10.0.0.7'#13#10));
    Check('no other file named: the same one', not Game.UseConfigFile('') and (Game.Server = 'Local'), Game.Server);
    try
      Game.UseConfigFile(Folder + 'gone.ini');
      Check('a file that is not there', false);
    except
      on E: Exception do
        Check('a file that is not there', (Pos(Folder + 'gone.ini', E.Message) > 0) and
          (Game.ConfigFileName = Folder + 'server.ini') and (Game.Server = 'Local'), E.Message);
    end;
    Named := Game.UseConfigFile(Folder + 'other.ini');
    Game.ReadConfigFile;
    Check('another file: its first server', Named and (Game.DataName = 'Else') and (Game.Address = '10.0.0.7'), Now);
    DeleteFile(Folder + 'other.ini');
  finally
    Names.Free;
    Copied.Free;
    Game.Free;
  end;
  LfsWriteFile(Folder + 'server.ini', AnsiString(Config));

  LfsWriteFile(Folder + 'srv.lfsproj', AnsiString(StringReplace(StringReplace(Project, '%N', 'srv', [rfReplaceAll]),
    '%S', Script, [])));
  Data := LfsUIDataFolder(Folder + 'srv.lfsproj');
  Check('a server''s data', LfsUIDataFolder(Folder + 'srv.lfsproj', 'One') = Data + 'One\', Data);
  ForceDirectories(Data + 'One');
  LfsWriteFile(Data + 'all.lyt', Layout(1));
  LfsWriteFile(Data + 'own.lyt', Layout(1));
  LfsWriteFile(Data + 'One\own.lyt', Layout(2));
  MakeMulti;
  Game := TLfsGame.Create(nil);
  Game.ConfigFile := Folder + 'server.ini';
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
  Group.Clear;
  Game.Free;
  Emulator.DataName := '';
  FreeAndNil(Multi);
  LfsDeleteFolder(Data);
end;

// The database is closed as a run ends, and a run on a copy of the data leaves the project's own as it was
procedure CheckDataCopy;
const
  Script =
    'const PRICE = 1; // setting: A price'#13#10 +
    'dbExec("CREATE TABLE IF NOT EXISTS t (n)"); dbExec("INSERT INTO t VALUES (1)");'#13#10 +
    'log("rows " + dbQuery("SELECT COUNT(*) AS n FROM t")[0].n + " price " + PRICE + " kept " + loadData("kept") + ' +
    '" given " + loadLayout("all")?.length);'#13#10 +
    'saveData("kept", "x" + loadData("kept"));'#13#10;
var
  Run: TLfsUIProjectRun;
  Other: TLfsDatabase;
  Own, Given, Copied: string;

  procedure RunOnce(const Name, Wanted: string);
  begin
    Log.Clear;
    Multi.Connect;
    Emulator.Process;
    CheckLog(Name, 'cpy: ' + Wanted);
    Multi.Disconnect;
  end;

  // Renamed and back: no program has it open
  function IsFree(const FileName: string): boolean;
  begin
    Result := RenameFile(FileName, FileName + '.x') and RenameFile(FileName + '.x', FileName);
  end;

begin
  LfsWriteFile(Folder + 'cpy.lfsproj', AnsiString(StringReplace(StringReplace(Project, '%N', 'cpy', [rfReplaceAll]),
    '%S', Script, [])));
  Emulator.DataName := 'Here';
  Given := LfsUIDataFolder(Folder + 'cpy.lfsproj');
  Own := LfsUIDataFolder(Folder + 'cpy.lfsproj', 'Here');
  ForceDirectories(Own);
  LfsWriteFile(Given + 'all.lyt', Layout(3));
  LfsWriteFile(LfsUISettingsFile(Own), 'PRICE=5');
  MakeMulti;
  Run := Multi.RunFor(Group.AddLine('cpy.lfsproj', Folder));
  RunOnce('on its own data', 'rows 1 price 5 kept  given 3');
  Check('the database is closed as the run ends', IsFree(Own + 'data.db') and not FileExists(Own + 'data.db-wal'));

  // While another program has it open, with what is not in the file itself yet
  Other := TLfsDatabase.Create(nil);
  Other.FileName := Own + 'data.db';
  Other.Exec('INSERT INTO t VALUES (2)', []);
  Copied := LfsNewTempFolder('LfsUIRun');
  Run.CopyDataTo(Copied);
  Other.Free;
  RunOnce('on a copy: what the data has, the settings and the files given too', 'rows 3 price 5 kept x given 3');
  RunOnce('... which goes on with it', 'rows 4 price 5 kept xx given 3');
  Check('... and is free after the run', IsFree(Copied + 'data.db'));
  Run.CopyDataTo('');
  LfsDeleteFolder(Copied);
  Check('... and deleted', not DirectoryExists(Copied));
  RunOnce('its own data again, as it was', 'rows 3 price 5 kept x given 3');

  Group.Clear;
  Emulator.DataName := '';
  FreeAndNil(Multi);
  LfsDeleteFolder(Given);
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

// The character is drawn: something of it is in the picture
function HasInk(C: WideChar): boolean;
var
  Bitmap: TBitmap;
  X, Y: Integer;
begin
  Result := false;
  Bitmap := TBitmap.Create;
  try
    Bitmap.Width := 40;
    Bitmap.Height := 40;
    Bitmap.Canvas.Brush.Color := clBlack;
    Bitmap.Canvas.FillRect(Rect(0, 0, 40, 40));
    LfsDrawText(Bitmap.Canvas, LfsWideToText(C), Rect(0, 0, 40, 40), 20, clWhite, baCenter);
    for X := 0 to 39 do
      for Y := 0 to 39 do
        if Bitmap.Canvas.Pixels[X, Y] <> clBlack then Result := true;
  finally
    Bitmap.Free;
  end;
end;

// The recording of CheckRecording looked at, and one of a game without projects
// The moments shown, a line each
function ShownText(Player: TLfsGamePlayer): string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to Player.ShownMoments.Count - 1 do
    Result := Result + TLfsMoment(Player.ShownMoments[i]).Text + #10;
end;

// An empty packet of this many bytes
procedure NewPacket(out Packet; Len: Integer; Kind: Byte);
begin
  FillChar(Packet, Len, 0);
  TLfsBuffer(Packet)[0] := Len div 4;
  TLfsBuffer(Packet)[1] := Kind;
end;

function Bytes(const Packet; Len: Integer): AnsiString;
begin
  SetString(Result, PAnsiChar(@Packet), Len);
end;

procedure PutPacket(Writer: TLfsUIRecordingWriter; const Packet; Len: Integer);
begin
  Writer.Note(rkInSim, 0, Bytes(Packet, Len));
end;

procedure CheckPlayer(const FileName: string);
var
  Player: TLfsGamePlayer;
  Recorder: TLfsGameRecorder;
  Race2: TLfsRace;
  Along: TStringList;
  Stream: TFileStream;
  Alone, Text: string;
  i, Count, Wrong: Integer;

  function Car: string;
  begin
    Result := 'none';
    if TLfsRace.Ready(Race2.Player(1)) then Result := Format('%s %d', [Race2.Track, Race2.Player(1).Info.X]);
  end;

  function At(Step: Integer): Int64;
  begin
    Result := Player.First + (Player.Last - Player.First) * Step div 20;
  end;

begin
  Along := TStringList.Create;
  Race2 := TLfsRace.Create(nil);
  Player := TLfsGamePlayer.Create(nil);
  Recorder := TLfsGameRecorder.Create(nil);
  try
    Race2.Game := Player;
    Race2.UpdateInterval := 0;
    Player.Active := true;
    Check('a player with no recording is not active', not Player.Active);
    Text := '';
    try
      Recorder.Game := Player;
    except
      on E: Exception do Text := E.Message;
    end;
    Check('a recording is no game to record', (Pos('TLfsGameEmulator', Text) > 0) and (Recorder.Game = nil), Text);
    Player.Open(FileName);
    Check('a player opens it', (Player.FileName = FileName) and (Player.Problem = '') and (Player.Server = 'Here') and
      (Player.Projects.CommaText = 'red,blue,green') and (Player.Now = Player.First) and Player.Active, Player.Projects.CommaText);
    Text := ShownText(Player);
    Check('the moments', (Pos('Me: 1:01.234, lap 1', Text) > 0) and (Pos('Me types: /i keep', Text) > 0) and
      (Pos('Me clicks "hud of red"', Text) > 0) and (Pos('Me types into "type in blue": abc', Text) > 0) and
      (Pos('Typed at the program: /i keep', Text) > 0) and (Pos('The connection to LFS is lost', Text) > 0), Text);
    Text := '';
    Check('without the scripts'' lines at first', (Pos('green: begins', ShownText(Player)) = 0) and (Player.ShownMoments.Count < Player.Moments.Count));
    Player.Kinds := [mkScript];
    Text := ShownText(Player);
    Check('... which are a kind too', (Pos('red: begins, a key of 8, limit 5', Text) > 0) and (Pos('green: begins', Text) > 0), Text);
    Player.Kinds := LfsAllMoments - LfsManyMoments;
    // Step by step, then by jumps
    for i := 0 to 20 do
      begin
        Player.MoveTo(At(i));
        Along.Add(Car);
      end;
    Wrong := 0;
    for i := 20 downto 0 do
      begin
        Player.MoveTo(At(i * 13 mod 21));
        if Car <> Along[i * 13 mod 21] then Inc(Wrong);
      end;
    Check('the race of a moment, whichever way it is come to', (Wrong = 0) and (Along.IndexOf('none') < 20) and
      (Pos('BL1 ', Along.Text) > 0), Along.CommaText);
    // The screen of this computer's player, as the emulator had it: the HUD, then the menu
    Player.MoveTo(Player.First);
    Check('nobody chosen: the one with the buttons', Player.Watched = 'Me', Player.Watched);
    Count := 0;
    Text := '';
    for i := 0 to 20 do
      begin
        Player.MoveTo(At(i));
        Count := Max(Count, Player.Screen.Count);
        for Wrong := 0 to Player.Screen.Count - 1 do Text := Text + TLfsShownButton(Player.Screen[Wrong]).Text + #10;
        Along[i] := Format('%d', [Player.Screen.Count]);
      end;
    Check('the screen of a moment', (Count > 2) and (Pos('hud of red', Text) > 0) and (Pos('hud of blue', Text) > 0), Text);
    Wrong := 0;
    for i := 20 downto 0 do
      begin
        Player.MoveTo(At(i * 13 mod 21));
        if Format('%d', [Player.Screen.Count]) <> Along[i * 13 mod 21] then Inc(Wrong);
      end;
    Check('... whichever way it is come to', Wrong = 0, Along.CommaText);
    Player.MoveTo(At(10));
    Player.Watched := 'Nobody';
    Check('nobody of that name: no screen', Player.Screen.Count = 0);
    Player.Find := 'me';
    Check('the one looked for is watched', Player.Watched = 'Me', Player.Watched);
    Player.Watched := 'Nobody';
    Player.MoveTo(At(11));
    Check('... but one chosen meanwhile stays', Player.Watched = 'Nobody', Player.Watched);
    Player.Find := '';
    Player.Find := 'me';
    Check('... until the next search', Player.Watched = 'Me', Player.Watched);
    // An ASCII one, a German, a Greek, a Turkish; a space for what nothing is
    Check('letters of every alphabet are drawn', HasInk('A') and HasInk(#$DF) and HasInk(#$3A9) and HasInk(#$15F) and not HasInk(' '));
    Player.Find := 'LAP 1';
    Check('looked for in any case', Pos('Me: 1:01.234, lap 1', ShownText(Player)) = 1, ShownText(Player));
    Player.MoveTo(Player.First);
    Player.GoNext;
    Check('the next of those shown', Player.Now = TLfsMoment(Player.ShownMoments[0]).At);
    Player.GoNext;
    Check('without another the end', Player.Now = Player.Last);
    Player.GoPrevious;
    Check('and back', Player.Now = TLfsMoment(Player.ShownMoments[0]).At);
    Player.Find := '';
    Player.Kinds := [mkLap];
    Check('one kind alone', (Pos('types', ShownText(Player)) = 0) and (Pos('lap 1', ShownText(Player)) > 0), ShownText(Player));
    Player.Kinds := LfsAllMoments - LfsManyMoments;
    Player.MoveTo(Player.First);
    Player.Speed := 1000;
    Player.Playing := true;
    Pass(300);
    Check('it plays to its end', not Player.Playing and (Player.Now = Player.Last));
    Log.Clear;
    Player.OnGauges := Log.Gauges;
    Player.OnPhysics := Log.Physics;
    for Count := 0 to 100 do
      Player.MoveTo(Player.First + (Player.Last - Player.First) * Count div 100);
    Check('the dashboard of then', Log.IndexOf('gear 4') >= 0, Log.CommaText);
    Check('... and the physics', Log.IndexOf(Format('physics %x', [OSO_ALL])) >= 0, Log.CommaText);
    Player.Close;
    Check('closed', (Player.FileName = '') and not Player.Active and (Player.Moments.Count = 0) and
      not TLfsRace.Ready(Race2.Player(1)));

    // A game alone, connected already
    Alone := Folder + 'alone' + LfsUIRecordingExt;
    Recorder.Game := Emulator;
    Emulator.Active := true;
    Emulator.Process;
    Recorder.Made := 'another program';
    Recorder.StartIn(Alone);
    Emulator.Process;
    Emulator.CarUpdate([LfsEmulatorCar(1, 5, 0, 60)]);
    Emulator.Lap(1, 65000, 65000, 1);
    Emulator.Process;
    Recorder.Stop;
    Recorder.Finish;
    Count := 0;
    Emulator.Active := false;
    Player.Open(Alone);
    Player.MoveTo(Player.Last);
    if TLfsRace.Ready(Race2.Player(1)) then Inc(Count);
    Check('a game without projects', (Count = 1) and (Pos('Me: 1:05.000, lap 1', ShownText(Player)) > 0) and
      (Player.Made = 'another program') and (Player.Projects.Count = 0), ShownText(Player));
    // Of one day all go into one file, one behind the other
    Recorder.Folder := Folder + 'many';
    Text := Recorder.Start;
    Emulator.Active := true;
    Emulator.Process;
    Emulator.Lap(1, 61000, 61000, 1);
    Emulator.Process;
    Recorder.Stop;
    Recorder.Finish;
    // A program closed by force while it wrote
    Stream := TFileStream.Create(Text, fmOpenReadWrite);
    Stream.Position := Stream.Size;
    Stream.WriteBuffer(PAnsiChar('half a block')^, 12);
    Stream.Free;
    // Another one that writes the same day's file: the next name
    Stream := TFileStream.Create(Text, fmOpenReadWrite or fmShareDenyWrite);
    Alone := Recorder.Start;
    Recorder.Stop;
    Recorder.Finish;
    Stream.Free;
    Check('a file that another program writes is left alone', Alone = ChangeFileExt(Text, ' (2)' + LfsUIRecordingExt), Alone);
    Alone := Recorder.Start;
    Emulator.Lap(1, 62000, 123000, 2);
    Emulator.Process;
    Recorder.Stop;
    Recorder.Finish;
    Check('all of a day are in one file', (Alone = Text) and
      (Text = Folder + 'many\Here\' + FormatDateTime('yyyy-mm-dd', Now) + LfsUIRecordingExt), Text + ' ' + Alone);
    Player.Open(Text);
    Alone := ShownText(Player);
    Check('... one behind the other, nothing lost by what was cut off', (Player.Problem = '') and
      (Pos('Me: 1:01.000, lap 1', Alone) > 0) and (Pos('Me: 1:02.000, lap 2', Alone) > Pos('Me: 1:01.000, lap 1', Alone)) and
      (Abs(Player.Date(Player.Last) - Now) < 1 / 24 / 60), Alone + Player.Problem);
    Player.Close;
    // The oldest days go, but for a file somebody named
    Text := Folder + 'kept\Here\';
    ForceDirectories(Text);
    Along.CommaText := '2026-01-01.lfsrec,2026-01-02.lfsrec,"2026-01-02 (2).lfsrec",2026-01-05.lfsrec,"2026-01-01 Bob.lfsrec",' +
      '"2026-01-01 (x).lfsrec",crash.lfsrec,2026-13-01.lfsrec,2026-01-01.txt';
    for i := 0 to Along.Count - 1 do
      LfsWriteFile(Text + Along[i], 'x');
    Recorder.Folder := Folder + 'kept';
    Recorder.Start;
    Recorder.Stop;
    Along.Clear;
    LfsFindFiles(Text + '*', Along);
    Check('a button''s number too large finds none', Emulator.Button(256 + 1, 0) = nil);
    Check('without KeepDays none is deleted', Along.Count = 10, Along.CommaText);
    Recorder.KeepDays := 2;
    Recorder.Start;
    Recorder.Stop;
    Recorder.KeepDays := 0;
    Along.Clear;
    LfsFindFiles(Text + '*', Along);
    Check('the last two days stay, and what somebody named', (Along.Count = 7) and (Along.IndexOf(Text + '2026-01-05.lfsrec') >= 0) and
      (Along.IndexOf(Text + '2026-01-02.lfsrec') < 0) and (Along.IndexOf(Text + '2026-01-02 (2).lfsrec') < 0) and
      (Along.IndexOf(Text + '2026-01-01.lfsrec') < 0) and (Along.IndexOf(Text + '2026-01-01 Bob.lfsrec') >= 0), Along.CommaText);
    // Over midnight
    LfsClockSimulate(true);
    try
      Recorder.Folder := Folder + 'days';
      Recorder.Start;
      Emulator.Lap(1, 63000, 186000, 3);
      Emulator.Process;
      LfsClockMove(LfsClockTime + 24 * 3600 * 1000);
      Emulator.Lap(1, 64000, 250000, 4);
      Emulator.Process;
      Recorder.Stop;
      Recorder.Finish;
    finally
      LfsClockSimulate(false);
    end;
    Along.Clear;
    LfsFindFiles(Folder + 'days\Here\*' + LfsUIRecordingExt, Along);
    Along.Sort;
    Check('the next day has a file of its own', Along.Count = 2, Along.CommaText);
    Player.Open(Along[1]);
    Check('... with who was there', (Player.Problem = '') and (Pos('Me: 1:04.000, lap 4', ShownText(Player)) > 0) and
      (Pos('lap 3', ShownText(Player)) = 0) and (Player.Watched = 'Me'), ShownText(Player));
    Player.Close;
    Emulator.Active := false;
  finally
    Recorder.Free;
    Player.Free;
    Race2.Free;
    Along.Free;
  end;
end;

type
  // How often a race told of no car
  TRaceWatch = class
    Empty: Integer;
    procedure Updated(Sender: TObject);
  end;

procedure TRaceWatch.Updated(Sender: TObject);
var
  Slot: Integer;
  Player: PLfsDriver;
begin
  Slot := 0;
  if not TLfsRace(Sender).NextReady(Slot, Player) then Inc(Empty);
end;

// Recordings made by hand: a player who takes another name, and what one of somebody else could have in it
procedure CheckByHand;
var
  Writer: TLfsUIRecordingWriter;
  Player: TLfsGamePlayer;
  Game2: TLfsGame;
  Come: IS_NCN;
  Name: IS_CPR;
  Button: IS_BTN;
  Click: IS_BTC;
  Car: IS_NPL;
  Begins: IS_RST;
  Moves: IS_MCI;
  State: IS_STA;
  Race2, Race3: TLfsRace;
  Watch: TRaceWatch;
  At: Int64;
  Wrong, i: Integer;
  Recording: TLfsUIRecording;
  Item: TLfsUIRecord;
  Packets: array[0..1499] of AnsiString;
  Sizes: TStringList;
  Locked: TFileStream;
  Text: string;

  // The packets Packets begins with, from the First one on, that do not come next
  function Differing(First: Integer): Integer;
  var
    Item: TLfsUIRecord;
    i: Integer;
  begin
    Result := 0;
    for i := First to High(Packets) do
      begin
        Item := Recording.Next;
        if (Item = nil) or (Item.Kind <> rkInSim) or (Item.Data <> Packets[i]) then Inc(Result);
        Item.Free;
      end;
  end;

  function FileOf(const Name: string): string;
  begin
    Result := Folder + Name + LfsUIRecordingExt;
  end;

  // Also while it is written
  function SizeOfFile(const Name: string): string;
  var
    Stream: TFileStream;
  begin
    Stream := TFileStream.Create(FileOf(Name), fmOpenRead or fmShareDenyNone);
    try
      Result := IntToStr(Stream.Size);
    finally
      Stream.Free;
    end;
  end;

  procedure Start(const Name: string);
  begin
    Writer := TLfsUIRecordingWriter.Create;
    Writer.Made := 'by hand';
    Writer.StartFile(FileOf(Name));
    Writer.Note(rkConnect, 0, LfsUIConnectionText(Emulator));
  end;

  // From LFS, and Sent by the projects then
  procedure Put(const Packet: AnsiString; const Sent: AnsiString = '');
  begin
    Sleep(5);
    Writer.Note(rkInSim, 0, Packet);
    if Sent <> '' then Writer.Note(rkSent, 0, Sent);
  end;

begin
  Player := TLfsGamePlayer.Create(nil);
  try
    NewPacket(Come, SizeOf(Come), ISP_NCN);
    Come.UCID := 3;
    LfsSetStr(Come.UName, 'bob');
    LfsSetStr(Come.PName, 'Bob');
    NewPacket(Name, SizeOf(Name), ISP_CPR);
    Name.UCID := 3;
    LfsSetStr(Name.PName, 'Bobby');
    NewPacket(Button, SizeOf(Button), ISP_BTN);
    Button.Size := (SizeOf(Button) + 4) div 4;
    Button.ReqI := 1;
    Button.UCID := 3;
    Button.W := 20;
    Button.H := 5;
    Start('renamed');
    Put(Bytes(Come, SizeOf(Come)), Bytes(Button, SizeOf(Button)) + 'one'#0);
    Put(Bytes(Name, SizeOf(Name)));
    // LFS asked who is there
    Come.ReqI := 1;
    LfsSetStr(Come.PName, 'Bobby');
    Put(Bytes(Come, SizeOf(Come)));
    Sleep(5);
    Writer.Free;
    Player.Open(FileOf('renamed'));
    At := 0;
    for i := 0 to Player.Moments.Count - 1 do
      if Pos('Bob is now Bobby', TLfsMoment(Player.Moments[i]).Text) = 1 then At := TLfsMoment(Player.Moments[i]).At;
    Player.MoveTo(Player.Last);
    Check('under a new name', (At > 0) and (Player.Watched = 'Bobby') and Player.IsWatchedHere and (Player.Screen.Count = 1),
      Format('%s, %d', [Player.Watched, Player.Screen.Count]));
    Player.MoveTo(At - 1);
    Check('... before it the same player under the old one', (Player.Watched = 'Bob') and Player.IsWatchedHere and
      (Player.Screen.Count = 1), Format('%s, %d', [Player.Watched, Player.Screen.Count]));
    Player.MoveTo(Player.First);
    Check('... and before they came nobody', not Player.IsWatchedHere and (Player.Screen.Count = 0));
    // A guest of a host elsewhere: LFS has its screen by 0 there, whether its connection is known before that or after
    NewPacket(Click, SizeOf(Click), ISP_BTC);
    for i := 0 to 1 do
      begin
        Start('guest');
        Button.UCID := 0;
        Come.ReqI := 1;
        Come.UCID := 0;
        Come.Flags := NCN_REMOTE;
        LfsSetStr(Come.PName, 'The server');
        if i = 0 then Put(Bytes(Come, SizeOf(Come)), Bytes(Button, SizeOf(Button)) + 'one'#0) else Put(Bytes(Come, SizeOf(Come)));
        Come.UCID := 5;
        Come.Flags := 0;
        LfsSetStr(Come.PName, 'Ann');
        Put(Bytes(Come, SizeOf(Come)));
        Come.UCID := 6;
        Come.Flags := NCN_REMOTE;
        LfsSetStr(Come.PName, 'Another');
        if i = 1 then Put(Bytes(Come, SizeOf(Come)), Bytes(Button, SizeOf(Button)) + 'one'#0) else Put(Bytes(Come, SizeOf(Come)));
        Put(Bytes(Click, SizeOf(Click)));
        Sleep(5);
        Writer.Free;
        Player.Open(FileOf('guest'));
        Player.MoveTo(Player.Last);
        Check(Format('a guest''s own screen, under its name (%d)', [i]), (Player.Watched = 'Ann') and (Player.Screen.Count = 1),
          Format('%s, %d', [Player.Watched, Player.Screen.Count]));
        Text := TLfsMoment(Player.Moments.Last).Text;
        Check('... who clicks there', Text = 'Ann clicks "one"', Text);
        Player.Watched := 'The server';
        Check('... and nothing on the server''s', (Player.Watched = 'The server') and (Player.Screen.Count = 0), IntToStr(Player.Screen.Count));
      end;
    Come.Flags := 0;
    Come.UCID := 3;
    Button.UCID := 3;
    // A race start, long before
    NewPacket(Car, SizeOf(Car), ISP_NPL);
    Car.PLID := 7;
    Car.NumP := 1;
    LfsSetStr(Car.PName, 'Racer');
    NewPacket(State, SizeOf(State), ISP_STA);
    State.ViewPLID := 9;
    State.RaceInProg := 1;
    LfsSetStr(State.Track, 'BL1');
    NewPacket(Begins, SizeOf(Begins), ISP_RST);
    NewPacket(Moves, SizeOf(Moves), ISP_MCI);
    Moves.NumC := 1;
    Moves.Info[0].PLID := 7;
    Moves.Info[0].Lap := 1;
    Start('started');
    Put(Bytes(State, SizeOf(State)));
    Put(Bytes(Car, SizeOf(Car)));
    Put(Bytes(Begins, SizeOf(Begins)), 'a line');
    Put(Bytes(Car, SizeOf(Car)));
    for i := 1 to 30 do
      begin
        Moves.Info[0].X := i shl 16;
        Put(Bytes(Moves, SizeOf(Moves)));
      end;
    // A block of its own, from which a jump begins
    Writer.Note(rkLog, 0, StringOfChar(AnsiChar('x'), 300000));
    Put(Bytes(Moves, SizeOf(Moves)));
    Sleep(3200);
    for i := 31 to 40 do
      begin
        if i = 36 then Put(Bytes(State, SizeOf(State)));
        Moves.Info[0].X := i shl 16;
        Put(Bytes(Moves, SizeOf(Moves)));
      end;
    Writer.Free;
    Watch := TRaceWatch.Create;
    Race2 := TLfsRace.Create(nil);
    Race3 := TLfsRace.Create(nil);
    try
      Race2.Game := Player;
      Race2.UpdateInterval := 0;
      Race3.Game := Player;
      Race3.UpdateInterval := 0;
      Player.Open(FileOf('started'));
      Player.MoveTo(Player.Last);
      Race2.OnUpdate := Watch.Updated;
      for i := 1 to 5 do
        Player.MoveTo(Player.Last - i * 500);
      Check('steps back tell of no empty race', (Watch.Empty = 0) and TLfsRace.Ready(Race2.Player(7)), IntToStr(Watch.Empty));
      Check('two races on a player show the same', TLfsRace.Ready(Race3.Player(7)) and
        (Race3.Player(7).Info.X = Race2.Player(7).Info.X) and (Race2.Track = 'BL1') and (Race3.Track = 'BL1'));
      Player.MoveTo(Player.First);
      Player.MoveTo(Player.Last);
      Check('the car LFS had in view', (Race2.ViewPLID = 9) and (Race3.ViewPLID = 9), IntToStr(Race2.ViewPLID));
      Player.Find := 'racer';
      Check('the one looked for is in view, in both', (Race2.ViewPLID = 7) and (Race3.ViewPLID = 7), IntToStr(Race2.ViewPLID));
      Wrong := 0;
      for i := 10 downto 0 do
        begin
          Player.MoveTo(Player.First + (Player.Last - Player.First) * (10 - i * 7 mod 11) div 10);
          if (Player.Now > Player.First) and (Race2.ViewPLID <> 7) then Inc(Wrong);
        end;
      Check('... at every other moment too', Wrong = 0, IntToStr(Wrong));
      Check('a driver without a connection is watched by the car', (Player.Watched = 'Racer') and Player.IsWatchedHere and (Player.Screen.Count = 0),
        Player.Watched);
      Player.Find := '';
      Player.MoveTo(Player.First);
      Player.MoveTo(Player.Last);
      Check('... and stays the one watched', (Race2.ViewPLID = 7) and (Player.Watched = 'Racer'), Player.Watched);
      Player.Watched := 'Nobody';
      Player.MoveTo(Player.First);
      Player.MoveTo(Player.Last);
      Check('... until another one is, who is not there', Race2.ViewPLID = 9, IntToStr(Race2.ViewPLID));
    finally
      Player.Close;
      Race3.Free;
      Race2.Free;
      Watch.Free;
    end;

    // A race that followed a game goes over to the player
    Game2 := TLfsGame.Create(nil);
    Race2 := TLfsRace.Create(nil);
    try
      Race2.Game := Game2;
      Check('a TLfsGame is LFS, a player is not', Race2.Game.IsLfs and Game2.IsLfs and not Player.IsLfs);
      Race2.Game := Player;
      Check('... and a race takes either', not Race2.Game.IsLfs and (Game2.FollowerCount = 0) and (Player.FollowerCount = 1));
      Player.Playing := true;
      FreeAndNil(Player);
      Check('a player freed while it plays', Race2.Game = nil);
      Race2.Game := Game2;
      FreeAndNil(Race2);
      Check('a race freed follows no more', Game2.FollowerCount = 0, IntToStr(Game2.FollowerCount));
    finally
      Race2.Free;
      Game2.Free;
    end;
    Player := TLfsGamePlayer.Create(nil);

    // Cars go into a recording as what they do otherwise than foretold: they come back as they were, whatever is in them
    RandSeed := 1;
    for i := 0 to High(Packets) do
      begin
        SetLength(Packets[i], 4 + 28 * (i mod 17));
        for Wrong := 5 to Length(Packets[i]) do
          Packets[i][Wrong] := AnsiChar(Random(256));
        // Half of them all lowest or highest, some a few cars again and again
        if i mod 4 = 1 then FillChar(Packets[i][1], Length(Packets[i]), (i and 4) * 63 + 3);
        for Wrong := 0 to i mod 17 - 1 do
          if i mod 3 = 0 then Packets[i][9 + 28 * Wrong] := AnsiChar(Wrong);
        Packets[i][1] := AnsiChar(Length(Packets[i]) div 4);
        Packets[i][2] := AnsiChar(ISP_MCI);
        Packets[i][4] := AnsiChar(i mod 17);
        // One that says it has another number of cars, and another kind of the same size
        if i mod 50 = 7 then Packets[i][4] := #200;
        if i mod 50 = 8 then Packets[i][2] := AnsiChar(ISP_NLP);
      end;
    Start('cars');
    for i := 0 to High(Packets) do
      Writer.Note(rkInSim, 0, Packets[i]);
    Writer.Free;
    Recording := TLfsUIRecording.Create(FileOf('cars'));
    try
      Recording.Next.Free;
      Recording.Next.Free;
      Wrong := Differing(0);
      Check('the cars of a recording are those of LFS', (Wrong = 0) and (Recording.Next = nil), IntToStr(Wrong));
      Check('... in more than one block', Recording.Mark.Position > 0);
      Recording.ReturnTo(Recording.Mark);
      Check('... whose last one is at its end', Recording.Next = nil);
    finally
      Recording.Free;
    end;
    // It collects in memory: the file grows every FlushMinutes, by a thread, and as it ends
    LfsClockSimulate(true);
    try
      Start('flushed');
      Writer.FlushMinutes := 2;
      Text := '';
      for i := 1 to 5 do
        begin
          Writer.Note(rkInSim, 0, Packets[i * 17 - 1]);
          LfsClockMove(LfsClockTime + 55000);
          Writer.Note(rkInSim, 0, Packets[i * 17 - 2]);
          Pass(60);
          Text := Text + SizeOfFile('flushed') + ' ';
        end;
      Writer.StopFile;
      Writer.Finish;
      Text := Text + SizeOfFile('flushed');
      Writer.Free;
    finally
      LfsClockSimulate(false);
    end;
    Sizes := TStringList.Create;
    try
      Sizes.CommaText := StringReplace(Text, ' ', ',', [rfReplaceAll]);
      Check('written every two minutes and at its end', (Sizes[0] = Sizes[1]) and (Sizes[1] <> Sizes[2]) and (Sizes[2] = Sizes[3]) and
        (Sizes[3] <> Sizes[5]), Text);
    finally
      Sizes.Free;
    end;
    // A disk that takes nothing for a while: told, and all of it is there in the end
    LfsClockSimulate(true);
    try
      Start('locked');
      Writer.OnProblem := Log.Line;
      Writer.FlushMinutes := 1;
      Locked := TFileStream.Create(FileOf('locked'), fmOpenRead or fmShareDenyNone);
      LockFile(Locked.Handle, Locked.Size, 0, 1000000, 0);
      Log.Clear;
      for i := 0 to 5 do
        begin
          if i = 4 then UnlockFile(Locked.Handle, StrToInt(SizeOfFile('locked')), 0, 1000000, 0);
          Writer.Note(rkInSim, 0, Packets[i * 17 + 16]);
          LfsClockMove(LfsClockTime + 61000);
          Pass(30);
        end;
      Check('a flush that fails is told, and tried again', Writer.Writes and (Pos('It is kept in memory and tried again: ', Log.Text) > 0),
        Log.Text);
      Writer.Free;
      Locked.Free;
    finally
      LfsClockSimulate(false);
    end;
    Recording := TLfsUIRecording.Create(FileOf('locked'));
    try
      Wrong := 0;
      i := 0;
      repeat
        Item := Recording.Next;
        if Item = nil then break;
        if Item.Kind = rkInSim then
          begin
            if Item.Data <> Packets[i * 17 + 16] then Inc(Wrong);
            Inc(i);
          end;
        Item.Free;
      until false;
      Check('... with nothing lost', (Wrong = 0) and (i = 6), Format('%d of %d', [Wrong, i]));
    finally
      Recording.Free;
    end;
    // However often LFS sends the cars, they go in ten times a second, all packets of an update or none
    LfsClockSimulate(true);
    try
      Start('often');
      Moves.Info[0].Info := CCI_FIRST;
      Moves.Info[1].Info := CCI_LAST;
      Moves.NumC := 2;
      for i := 1 to 200 do
        begin
          Moves.Info[0].X := i;
          Moves.Info[0].Info := CCI_FIRST;
          Moves.Info[1].Info := 0;
          Writer.Taken(ikInSim, 0, Moves, 4 + 2 * SizeOf(CompCar));
          Moves.Info[0].Info := 0;
          Moves.Info[1].Info := CCI_LAST;
          Writer.Taken(ikInSim, 0, Moves, 4 + 2 * SizeOf(CompCar));
          LfsClockMove(LfsClockTime + 10);
        end;
      Writer.Free;
    finally
      LfsClockSimulate(false);
    end;
    Recording := TLfsUIRecording.Create(FileOf('often'));
    try
      Wrong := 0;
      repeat
        Item := Recording.Next;
        if Item = nil then break;
        if Item.Kind = rkInSim then Inc(Wrong);
        Item.Free;
      until false;
      Check('100 updates a second become ten', (Wrong mod 2 = 0) and (Wrong >= 38) and (Wrong <= 44), IntToStr(Wrong));
    finally
      Recording.Free;
    end;
    // A block whose records are shorter than the cars of one packet
    Start('short');
    Writer.Note(rkInSim, 0, Packets[16]);
    Writer.Free;
    Recording := TLfsUIRecording.Create(FileOf('short'));
    try
      Recording.Next.Free;
      Recording.Next.Free;
      Item := Recording.Next;
      Check('... in a short block too', (Item <> nil) and (Item.Data = Packets[16]));
      Item.Free;
    finally
      Recording.Free;
    end;

    Start('number');
    Put(Bytes(Come, SizeOf(Come)));
    Writer.Note(rkLog, 2000000000, 'of no project');
    Writer.Free;
    Player.Open(FileOf('number'));
    Check('a project''s number that cannot be', Pos('damaged', Player.Problem) > 0, Player.Problem);
  finally
    Player.Free;
  end;
end;

type
  // The time shown as a player told of a contact
  TContactWatch = class
    At: Int64;
    procedure Told(Sender: TObject);
  end;

procedure TContactWatch.Told(Sender: TObject);
begin
  At := TLfsGamePlayer(Sender).Now;
end;

// The bytes in the address of a contact
function LinkBytes(const Link: string): AnsiString;
const
  Letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';
var
  Packed64: TMemoryStream;
  Zip: TDecompressionStream;
  Value, Bits, i, Count: Integer;
  Part: Byte;
  Bytes: array[0..4095] of AnsiChar;
begin
  Value := 0;
  Bits := 0;
  Packed64 := TMemoryStream.Create;
  Zip := nil;
  try
    for i := Pos('#', Link) + 2 to Length(Link) do
      begin
        Value := (Value shl 6 or (Pos(Link[i], Letters) - 1)) and $FFFFFF;
        Inc(Bits, 6);
        if Bits < 8 then continue;
        Dec(Bits, 8);
        Part := Value shr Bits;
        Packed64.WriteBuffer(Part, 1);
      end;
    Packed64.Position := 0;
    Zip := TDecompressionStream.Create(Packed64);
    Result := '';
    repeat
      Count := Zip.Read(Bytes, SizeOf(Bytes));
      SetLength(Result, Length(Result) + Count);
      if Count > 0 then Move(Bytes, Result[Length(Result) - Count + 1], Count);
    until Count = 0;
  finally
    Zip.Free;
    Packed64.Free;
  end;
end;

// Path becomes one from a file as LFS has it: the built-in circuit, with other splits, at its nodes 10 and 30
procedure LoadSplitCircuit(Path: TLfsTrackPath);
const
  Smx = 'data\smx\';
var
  Header: array[0..13] of Integer;
  Node: array[0..10] of Integer;
  Stream: TMemoryStream;
  i: Integer;

  procedure Put(Index: Integer; Value: Single);
  begin
    Move(Value, Node[Index], 4);
  end;

begin
  Path.MakeCircuit;
  Stream := TMemoryStream.Create;
  try
    FillChar(Header, SizeOf(Header), 0);
    Move(AnsiString('SRPATH')[1], Header, 6);
    Header[7] := 10;
    Header[8] := 30;
    Header[9] := -1;
    Stream.WriteBuffer(Header, SizeOf(Header));
    for i := 0 to Path.Count - 1 do
      with Path.Nodes[i] do
        begin
          FillChar(Node, SizeOf(Node), 0);
          Node[1] := Round(X * 65536);
          Node[2] := Round(Y * 65536);
          Put(4, DirX);
          Put(5, DirY);
          Put(7, OuterLeft);
          Put(8, OuterRight);
          Put(9, RoadLeft);
          Put(10, RoadRight);
          Stream.WriteBuffer(Node, SizeOf(Node));
        end;
    ForceDirectories(Folder + Smx);
    Stream.SaveToFile(Folder + Smx + 'BL1.pth');
  finally
    Stream.Free;
  end;
  Check('a path with splits is loaded', Path.LoadTrack(Folder, 'BL1'));
end;

// The address of a contact: cars that drive 20 m/s north, the second one 2 m beside the first and put away 1 s after it
procedure CheckIncident;
const
  // What happened; the track; the date (0); 50 steps before, 81 in all; 6.4 m/s; two cars; Ann there at all steps
  Head = #17'Ann and Bob touch'#3'BL1'#0#50#81#64#2#3'Ann'#3'XFG'#0#81;
  // Ann's heights, 0.1 m higher each step from 5 m under that of the contact on, then her heading, 90 degrees and on by half
  // a one at each step; 12 degrees to the left, 9/15 throttle, no brake
  Climb = #199#1#4#0#0#0;
  Did = #1#23#9#0;
var
  Cars: TLfsCarPaths;
  Road: TLfsTrackPath;
  Bytes: AnsiString;
  Link: string;
  Contact: Int64;
  c, i, Without: Integer;
begin
  SetLength(Cars, 2);
  for c := 0 to 1 do
    with Cars[c] do
      begin
        Name := Copy('AnnBob', 1 + 3 * c, 3);
        Car := 'XFG';
        SetLength(At, 100);
        SetLength(Points, 100);
        SetLength(Heights, 100);
        SetLength(Headings, 100);
        for i := 0 to 99 do
          begin
            At[i] := Int64(i) * (LfsTicks div 10);
            Heights[i] := 30 + i / 10;
            Headings[i] := 16384 + 364 * i;
            Points[i] := LfsPoint(100 + 2 * c, 2 * i + 500 * Ord((c = 1) and (i > 70)));
          end;
      end;
  Cars[0].Controls.Known := true;
  Cars[0].Controls.Steer := -12;
  Cars[0].Controls.Throttle := 9;
  Contact := 60 * (LfsTicks div 10);
  Road := TLfsTrackPath.Create;
  try
    Link := LfsUIIncidentLink('Ann and Bob touch', 'BL1', EncodeDate(2000, 1, 1), Contact, 6.4, Cars, Road);
    Check('a contact as an address', (Pos(LfsIncidentPage + '#2', Link) = 1) and (Length(Link) < 250), Link);
    Bytes := LinkBytes(Link);
    Check('... what, where and when, its steps and cars', Copy(Bytes, 1, Length(Head)) = AnsiString(Head));
    Check('... the second one until it was put somewhere else', Pos(AnsiString(#3'Bob'#3'XFG'#0#61), Bytes) > 0);
    Check('... its heights from the first car''s on', Pos(AnsiString(Climb), Bytes) > 0);
    Check('... what the first driver did, of the second one nothing', (Pos(AnsiString(Did + #3'Bob'), Bytes) > 0) and
      (Copy(Bytes, Length(Bytes) - 1, 2) = #0#0));
    Without := Length(Bytes);
    Road.MakeCircuit;
    Bytes := LinkBytes(LfsUIIncidentLink('x', 'BL1', EncodeDate(2000, 1, 1), Contact, 6.4, Cars, Road));
    Check('... with the road beside it', Length(Bytes) = Without - 16, IntToStr(Length(Bytes) - Without));
    for i := 0 to 99 do Cars[0].Points[i].X := 1;
    Bytes := LinkBytes(LfsUIIncidentLink('x', 'BL1', EncodeDate(2000, 1, 1), Contact, 6.4, Cars, Road));
    Check('... when there is any near', Length(Bytes) > Without + 20, IntToStr(Length(Bytes) - Without));
    Check('... and where on the lap it was, with the sector', Pos(AnsiString(#42'BL1, 120 m after the finish line, sector 1'), Bytes) > 0);
    LoadSplitCircuit(Road);
    Bytes := LinkBytes(LfsUIIncidentLink('x', 'BL1', EncodeDate(2000, 1, 1), Contact, 6.4, Cars, Road));
    Check('... by the splits of the track', Pos(AnsiString(#42'BL1, 120 m after the finish line, sector 2'), Bytes) > 0);
    Check('the sectors begin at the splits', (Length(Road.LapSplits) = 2) and (Abs(Road.LapSplits[0] - 100) < 0.01) and
      (Road.SectorAt(99) = 1) and (Road.SectorAt(101) = 2) and (Road.SectorAt(Road.LapLength - 1) = 3));
    Road.MakeCircuit;
    Check('those of the circuit are near its thirds', (Length(Road.LapSplits) = 2) and (Abs(Road.LapSplits[0] - Road.LapLength / 3) < 5) and
      (Abs(Road.LapSplits[1] - Road.LapLength * 2 / 3) < 5));
    Bytes := LinkBytes(LfsUIIncidentLink(StringOfChar('x', 1000), '', EncodeDate(2000, 1, 1), Contact, 6.4, Cars, Road));
    Check('a long line is cut', Copy(Bytes, 1, 2) = #203#1, IntToStr(Byte(Bytes[1])));
    // Bob is put onto the circuit after a second, far from where they touched
    for i := 0 to 99 do
      begin
        Cars[0].Points[i] := LfsPoint(900, 2 * i);
        Cars[1].Points[i] := LfsPoint(902 - 900 * Ord(i > 70), 2 * i);
      end;
    Bytes := LinkBytes(LfsUIIncidentLink('x', 'BL1', EncodeDate(2000, 1, 1), Contact, 6.4, Cars, Road));
    Check('no road from where a car was put', Bytes[Length(Bytes)] = #0, IntToStr(Length(Bytes) - Without));
    // LFS tells it 0.6 s later; Ann has stood there for long, Bob drives into her
    for i := 0 to 99 do
      begin
        Cars[0].Points[i] := LfsPoint(100, 124);
        Cars[1].Points[i] := LfsPoint(100, 2 * i);
      end;
    Check('the time goes by the car that drives', LfsContactTime(Cars, [LfsPoint(100, 124), LfsPoint(100, 120)],
      66 * (LfsTicks div 10)) = Contact, IntToStr(LfsContactTime(Cars, [LfsPoint(100, 124), LfsPoint(100, 120)],
      66 * (LfsTicks div 10)) div (LfsTicks div 10)));
    Check('none before the car was there', LfsUIIncidentLink('x', '', 0, -LfsTicks, 0, Cars, Road) = '');
  finally
    Road.Free;
  end;
end;

// The last seconds of the cars as a runner keeps them: which contact its address shows, and how long both take with 40 cars
procedure CheckIncidentWatch;
const
  Every = 100; // ms
var
  Watch: TLfsUIIncidentWatch;
  Race: TLfsRace;
  Moves: IS_MCI;
  Hit: IS_CON;
  Car: IS_NPL;
  Step, First, i: Integer;
  Link: string;
  Since, Kept, Made: Double;

  // The seconds since 2000 the address has, from which second on it was
  function SecondOf(const Link: string): Integer;
  var
    Bytes: AnsiString;
    At, Shift: Integer;
  begin
    Bytes := LinkBytes(Link);
    // Behind 'x' and no track
    At := 4;
    Shift := 0;
    Result := 0;
    repeat
      Result := Result or ((Byte(Bytes[At]) and $7F) shl Shift);
      Inc(Shift, 7);
      Inc(At);
    until Byte(Bytes[At - 1]) < $80;
  end;

  procedure Drive(Steps: Integer);
  var
    n, i: Integer;
  begin
    for n := 1 to Steps do
      begin
        while LfsClockMove(LfsClockTime + Every) do ;
        Inc(Step);
        First := 1;
        while First <= 40 do
          begin
            FillChar(Moves, SizeOf(Moves), 0);
            Moves._Type := ISP_MCI;
            Moves.NumC := Min(MCI_MAX_CARS, 41 - First);
            for i := 0 to Moves.NumC - 1 do
              begin
                Moves.Info[i].PLID := First + i;
                Moves.Info[i].X := (First + i) * 2 * 65536;
                Moves.Info[i].Y := Step * 2 * 65536;
              end;
            Since := LfsSeconds;
            Watch.Take(Moves, Race);
            Kept := Kept + LfsSeconds - Since;
            Inc(First, MCI_MAX_CARS);
          end;
      end;
  end;

  procedure Touch;
  begin
    FillChar(Hit, SizeOf(Hit), 0);
    Hit._Type := ISP_CON;
    Hit.A.PLID := 1;
    Hit.B.PLID := 2;
    Hit.A.X := 2 * 16;
    Hit.A.Y := Step * 2 * 16;
    Watch.Take(Hit, Race);
  end;

begin
  Kept := 0;
  Step := 0;
  LfsClockSimulate(true);
  Watch := TLfsUIIncidentWatch.Create;
  Race := TLfsRace.Create(nil);
  try
    Drive(200);
    Check('no contact, no address', Watch.Link('x', 1, 2, Race) = '');
    Touch;
    Drive(10);
    Touch;
    Drive(15);
    Touch;
    Drive(30);
    Link := Watch.Link('x', 2, 1, Race);
    i := SecondOf(Link);
    Drive(31);
    Touch;
    Drive(30);
    Check('of contacts one after the other the first', (i > 0) and (SecondOf(Watch.Link('x', 1, 2, Race)) - i in [8..9]),
      IntToStr(SecondOf(Watch.Link('x', 1, 2, Race)) - i));
    Check('of two other cars none', Watch.Link('x', 1, 3, Race) = '');
    Since := LfsSeconds;
    for i := 1 to 20 do Watch.Link('x', 1, 2, Race);
    Made := (LfsSeconds - Since) / 20;
    // LFS's answer about a car that is there, then somebody else in it
    FillChar(Car, SizeOf(Car), 0);
    Car._Type := ISP_NPL;
    Car.PLID := 1;
    Car.NumP := 1;
    Car.ReqI := 1;
    Watch.Take(Car, Race);
    Check('an answer about a car changes nothing', Watch.Link('x', 1, 2, Race) <> '');
    Car.ReqI := 0;
    Watch.Take(Car, Race);
    Check('of a driver who has the car now none', Watch.Link('x', 1, 2, Race) = '');
    Drive(10);
    Touch;
    Check('another one of theirs', Watch.Link('x', 1, 2, Race) <> '');
    Watch.Clear;
    Check('none of another connection', Watch.Link('x', 1, 2, Race) = '');
    Drive(10);
    Touch;
    Drive(160);
    Check('forgotten after some seconds', Watch.Link('x', 1, 2, Race) = '');
    Check('40 cars cost next to nothing', (Kept / Step < 0.0002) and (Made < 0.02),
      Format('%.1f us an update, %.2f ms an address', [Kept / Step * 1E6, Made * 1000]));
    if ParamStr(1) = 'measure' then
      Writeln(Format('%.1f us an update of 40 cars, %.2f ms an address', [Kept / Step * 1E6, Made * 1000]));
  finally
    Race.Free;
    Watch.Free;
    LfsClockSimulate(false);
  end;
end;

// A contact looked at: two recorded by hand, at 8 s and 13 s, of two cars that drive side by side for 20 s
procedure CheckContacts;
const
  Name = 'contacts';
var
  Writer: TLfsUIRecordingWriter;
  Player: TLfsGamePlayer;
  Map: TLfsRaceMap;
  Car: IS_NPL;
  Moves: IS_MCI;
  Hit: IS_CON;
  Contacts: array[0..1] of TLfsMoment;
  Middle: TLfsPoint;
  Path: TLfsCarPath;
  Watch: TContactWatch;
  FileName: string;
  From: Double;
  i, Count: Integer;

  // Seconds from the contact
  function Gone(Contact: TLfsMoment; const At: Int64): Double;
  begin
    Result := (At - Contact.At) / LfsTicks;
  end;

begin
  FileName := Folder + Name + LfsUIRecordingExt;
  NewPacket(Car, SizeOf(Car), ISP_NPL);
  Car.NumP := 1;
  NewPacket(Moves, SizeOf(Moves), ISP_MCI);
  Moves.Size := (4 + 2 * SizeOf(CompCar)) div 4;
  Moves.NumC := 2;
  Moves.Info[0].PLID := 7;
  Moves.Info[0].Info := CCI_FIRST;
  Moves.Info[1].PLID := 9;
  Moves.Info[1].Info := CCI_LAST;
  Moves.Info[1].X := 2 shl 16;
  Moves.Info[1].Z := 3 shl 16;
  NewPacket(Hit, SizeOf(Hit), ISP_CON);
  Hit.SpClose := 50;
  Hit.A.PLID := 7;
  Hit.B.PLID := 9;
  Hit.B.Steer := AnsiChar(-20);
  Hit.B.ThrBrk := $3F;
  LfsClockSimulate(true);
  Player := TLfsGamePlayer.Create(nil);
  try
    Writer := TLfsUIRecordingWriter.Create;
    try
      Writer.StartFile(FileName);
      Writer.Note(rkConnect, 0, LfsUIConnectionText(Emulator));
      Car.PLID := 7;
      LfsSetStr(Car.PName, 'Ann');
      PutPacket(Writer, Car, SizeOf(Car));
      Car.PLID := 9;
      LfsSetStr(Car.PName, 'Bob');
      PutPacket(Writer, Car, SizeOf(Car));
      for i := 0 to 200 do
        begin
          Moves.Info[0].Y := i shl 16;
          Moves.Info[1].Y := i shl 16;
          PutPacket(Writer, Moves, 4 + 2 * SizeOf(CompCar));
          Hit.A.X := -1000;
          if i = 130 then
            begin
              Hit.A.X := 0;
              Hit.A.Y := 125 * 16;
            end;
          if (i = 80) or (i = 130) then PutPacket(Writer, Hit, SizeOf(Hit));
          LfsClockMove(LfsClockTime + 100);
        end;
    finally
      Writer.Free;
    end;
    LfsClockSimulate(false);
    Player.Open(FileName);
    Count := 0;
    for i := 0 to Player.Moments.Count - 1 do
      if TLfsMoment(Player.Moments[i]).Kind = mkContact then
        begin
          if Count <= 1 then Contacts[Count] := TLfsMoment(Player.Moments[i]);
          Inc(Count);
        end;
    Check('two contacts, with their cars', (Count = 2) and (Contacts[0].Cars[0] = 7) and (Contacts[0].Cars[1] = 9), IntToStr(Count));
    if Count <> 2 then exit;
    Player.Speed := 10;
    Player.ShowMoment(Contacts[0]);
    Check('a contact begins 5 s before it, slowly, and plays', (Player.Contact = Contacts[0]) and Player.Playing and
      (Abs(Gone(Contacts[0], Player.Now) + 5) < 0.1) and (Player.Speed = LfsContactSpeed), Format('%.2f', [Gone(Contacts[0], Player.Now)]));
    Check('... with the ways of both cars', Player.PathCount = 2, IntToStr(Player.PathCount));
    Check('... as an address', Pos(LfsIncidentPage + '#', Player.ContactLink) = 1, Player.ContactLink);
    Path := Player.Paths[1];
    Check('... by their drivers'' names', (Player.Paths[0].Name = 'Ann') and (Path.Name = 'Bob'), Path.Name);
    Check('... from 5 s before to 3 s after it', (Length(Path.At) >= 79) and (Length(Path.At) <= 82) and
      (Abs(Gone(Contacts[0], Path.At[0]) + 5) < 0.2) and (Abs(Gone(Contacts[0], Path.At[High(Path.At)]) - 3) < 0.2), IntToStr(Length(Path.At)));
    Check('... in metres, with their heights', (Path.Points[0].X = 2) and (Path.Heights[0] = 3) and
      (Path.Points[10].Y - Path.Points[0].Y = 10));
    Check('... with what their drivers did', Player.Paths[0].Controls.Known and (Path.Controls.Steer = -20) and
      (Path.Controls.Throttle = 3) and (Path.Controls.Brake = 15) and (Contacts[0].Closing = 5));
    From := LfsSeconds;
    Pass(600);
    Check('at half the speed', Abs(Gone(Contacts[0], Player.Now) + 5 - (LfsSeconds - From) / 2) < 0.15, Format('%.2f', [Gone(Contacts[0], Player.Now)]));
    Player.Speed := 50;
    Pass(400);
    Check('it stops 3 s after it, still looked at', not Player.Playing and (Player.Contact = Contacts[0]) and
      (Abs(Gone(Contacts[0], Player.Now) - 3) < 0.01), Format('%.2f', [Gone(Contacts[0], Player.Now)]));
    Player.Speed := LfsContactSpeed;
    Player.GoNext;
    Check('the next one is the second', (Player.Contact = Contacts[1]) and Player.Playing and (Player.Speed = LfsContactSpeed));
    Player.GoPrevious;
    Check('... and back', Player.Contact = Contacts[0]);
    Player.MoveTo(Contacts[0].At);
    Check('any time of it stays with it', Player.Contact = Contacts[0]);
    Watch := TContactWatch.Create;
    Player.OnContact := Watch.Told;
    Player.MoveTo(Contacts[0].At + 4 * LfsTicks);
    Check('left for another time, it is told at that time', Watch.At = Contacts[0].At + 4 * LfsTicks);
    Player.ShowMoment(Contacts[0]);
    Player.ShowMoment(TLfsMoment(Player.Moments[0]));
    Check('... for another moment too, which stands still as it did before', (Watch.At = TLfsMoment(Player.Moments[0]).At) and not Player.Playing);
    Player.Playing := true;
    Player.ShowMoment(Contacts[0]);
    Player.ShowMoment(TLfsMoment(Player.Moments[0]));
    Check('... or plays on', Player.Playing);
    Player.Playing := false;
    Player.OnContact := nil;
    Watch.Free;
    Player.ShowMoment(Contacts[0]);
    Player.MoveTo(Contacts[0].At + 4 * LfsTicks);
    Check('... one beyond leaves it, at the speed before', (Player.Contact = nil) and (Player.PathCount = 0) and
      (Player.Speed = 10) and (Player.ContactLink = ''));
    Player.ShowMoment(Contacts[0]);
    Player.Speed := 50;
    Pass(400);
    Player.Playing := true;
    Check('playing on from its end leaves it too, a speed chosen meanwhile stays', (Player.Contact = nil) and Player.Playing and (Player.Speed = 50));
    Player.Playing := false;
    Player.Speed := 10;
    // LFS told of the second one half a second later: its place is where the cars were then
    Player.ShowMoment(Contacts[1]);
    Check('a contact is when its cars were at its place', Abs(Gone(Contacts[1], Player.ContactAt) + 0.5) < 0.06,
      Format('%.2f', [Gone(Contacts[1], Player.ContactAt)]));
    Check('... from which it is looked at', (Player.Now = Player.ContactAt - LfsContactBefore) and (Player.Contact = Contacts[1]) and
      (Abs(Player.Paths[1].At[0] - Player.Now) < 0.2 * LfsTicks));
    Player.ShowMoment(Contacts[0]);
    Check('... or when LFS told of it, where no car was there', Player.ContactAt = Contacts[0].At);
    Player.Close;
    Check('... and so does closing', (Player.Contact = nil) and (Player.PathCount = 0) and (Player.Speed = 10));
  finally
    LfsClockSimulate(false);
    Player.Free;
  end;
  // The map as close as a part of the world lets it
  Map := TLfsRaceMap.Create(nil);
  try
    Map.SetBounds(0, 0, 400, 300);
    Map.AddPoint(1, -500, -500, 0, 0, mpsMoving);
    Map.AddPoint(2, 500, 500, 0, 0, mpsMoving);
    for i := 0 to 1 do
      begin
        Map.Rotation := i * 90;
        Map.FitTo(LfsRect(100, 100, 140, 120));
        Middle := Map.TranslatePoint(LfsPoint(120, 110));
        Check(Format('a part of the map in its middle, turned by %d', [i * 90]), (Abs(Middle.X - 200) < 0.5) and (Abs(Middle.Y - 150) < 0.5) and
          (Abs(Map.Zoom - (10 - 2.5 * i)) < 0.01), Format('%.1f, %.1f, %.2f', [Middle.X, Middle.Y, Map.Zoom]));
        // A car drives out of the world there was
        Map.AddPoint(3 + i, 3000 + i * 1000, -2000 - i * 3000, 0, 0, mpsMoving);
        Middle := Map.TranslatePoint(LfsPoint(120, 110));
        Check('... stays there as the world grows', (Abs(Middle.X - 200) < 0.5) and (Abs(Middle.Y - 150) < 0.5),
          Format('%.1f, %.1f', [Middle.X, Middle.Y]));
      end;
    Map.FitToWindow;
    Check('... and the whole again', Map.Zoom < 1, Format('%.2f', [Map.Zoom]));
  finally
    Map.Free;
  end;
end;

// A day with two races of a minute, two hours without anybody between them; then more is written while it is looked at
// The rows of a timeline 150 pixels high, whose player shows laps and contacts: a click on a name, and the box before it
procedure CheckRows(Timeline: TLfsTimeline);
var
  Picture: TBitmap;
  Kinds: TLfsMomentKinds;

  procedure Click(Y: Integer);
  begin
    Timeline.Perform(WM_LBUTTONDOWN, 0, MakeLong(40, Y));
    Timeline.Perform(WM_LBUTTONUP, 0, MakeLong(40, Y));
  end;

  // Of a box in the upper and the lower half
  function Boxes: string;
  begin
    Picture.Canvas.Lock; // else its handle goes with the next message the VCL has worked off
    try
      Timeline.PaintTo(Picture.Canvas.Handle, 0, 0);
      Result := Format('%.6x %.6x', [Picture.Canvas.Pixels[15, 58], Picture.Canvas.Pixels[15, 107]]);
    finally
      Picture.Canvas.Unlock;
    end;
  end;

begin
  Kinds := Timeline.Player.Kinds;
  Picture := TBitmap.Create;
  try
    Picture.Width := Timeline.Width;
    Picture.Height := Timeline.Height;
    Check('a timeline has a row for each kind', Timeline.Rows = LfsAllMoments);
    Timeline.Rows := [mkLap, mkContact];
    Check('two rows share its height', Boxes = Format('%.6x %.6x', [LfsMomentColors[mkLap], LfsMomentColors[mkContact]]), Boxes);
    Click(107);
    Check('... a click on the second switches its kind', Timeline.Player.Kinds = Kinds - [mkContact]);
    Click(107);
    Click(40);
    Check('... one on the first the other', Timeline.Player.Kinds = Kinds - [mkLap]);
    Timeline.Player.Kinds := Kinds;
    Timeline.Rows := [];
    Click(58);
    Check('without a row there is none to click', (Timeline.Player.Kinds = Kinds) and (Boxes = 'FFFFFF FFFFFF'), Boxes);
  finally
    Timeline.Rows := LfsAllMoments;
    Picture.Free;
  end;
end;

procedure CheckDay;
var
  Writer: TLfsUIRecordingWriter;
  Player: TLfsGamePlayer;
  Timeline: TLfsTimeline;
  Map: TLfsRaceMap;
  Race2: TLfsRace;
  Car: IS_NPL;
  Moves: IS_MCI;
  Begins: IS_RST;
  Leaves: IS_PLL;
  Line: IS_MSO;
  FileName: string;
  First: TObject;
  Gap: TLfsRecordedGap;
  Middle: TLfsPoint;
  Spot: TPoint;
  Last: Int64;
  i, X, Wrong, Count: Integer;

  procedure Later(Seconds: Integer);
  begin
    LfsClockMove(LfsClockTime + Seconds * 1000);
  end;

  // A minute of car 7
  procedure Race(Metres: Integer);
  var
    i: Integer;
  begin
    PutPacket(Writer, Car, SizeOf(Car));
    PutPacket(Writer, Begins, SizeOf(Begins));
    PutPacket(Writer, Car, SizeOf(Car));
    for i := 1 to 60 do
      begin
        Moves.Info[0].X := (Metres + i) shl 16;
        PutPacket(Writer, Moves, 4 + SizeOf(CompCar));
        Later(1);
      end;
    PutPacket(Writer, Leaves, SizeOf(Leaves));
  end;

  procedure Start;
  begin
    Writer := TLfsUIRecordingWriter.Create;
    Writer.StartFile(FileName);
    Writer.Note(rkConnect, 0, LfsUIConnectionText(Emulator));
  end;

  function RaceStart(Index: Integer): Int64;
  begin
    Result := TLfsRecordedRace(Player.Races[Index]).Start;
  end;

begin
  FileName := Folder + 'day' + LfsUIRecordingExt;
  NewPacket(Car, SizeOf(Car), ISP_NPL);
  Car.NumP := 1;
  Car.PLID := 7;
  NewPacket(Moves, SizeOf(Moves), ISP_MCI);
  Moves.Size := (4 + SizeOf(CompCar)) div 4;
  Moves.NumC := 1;
  Moves.Info[0].PLID := 7;
  Moves.Info[0].Lap := 1;
  Moves.Info[0].Info := CCI_FIRST or CCI_LAST;
  NewPacket(Begins, SizeOf(Begins), ISP_RST);
  Begins.RaceLaps := 5;
  LfsSetStr(Begins.Track, 'BL1');
  NewPacket(Leaves, SizeOf(Leaves), ISP_PLL);
  Leaves.PLID := 7;
  NewPacket(Line, SizeOf(Line), ISP_MSO);
  Line.UserType := MSO_SYSTEM;
  LfsSetStr(Line.Msg, 'LFS says so');
  Player := TLfsGamePlayer.Create(nil);
  Race2 := TLfsRace.Create(nil);
  Timeline := TLfsTimeline.CreateParented(GetDesktopWindow);
  try
    Race2.UpdateInterval := 0;
    Race2.Game := Player;
    Timeline.Visible := false;
    Timeline.SetBounds(0, 0, 1126 + 12, 150);
    Timeline.Player := Player;
    LfsClockSimulate(true);
    try
      Start;
      Race(100);
      // Lines alone are nothing that happened
      Later(3600);
      PutPacket(Writer, Line, SizeOf(Line));
      Writer.Note(rkLog, 0, 'a script''s line');
      Later(3600);
      Race(200);
      Writer.Free;
    finally
      LfsClockSimulate(false);
    end;
    Player.Open(FileName);
    Check('two races, and a gap', (Player.Races.Count = 2) and (Player.GapCount = 1), Format('%d, %d', [Player.Races.Count, Player.GapCount]));
    if Player.GapCount <> 1 then exit;
    Gap := Player.Gaps[0];
    Check('... half a minute from what was before and after it', Abs((Gap.Till - Gap.From) / LfsTicks - 7140) < 2,
      Format('%.0f', [(Gap.Till - Gap.From) / LfsTicks]));
    X := Timeline.XOf(Gap.Till) - Timeline.XOf(Gap.From);
    Check('... that is narrow in the timeline', (X >= 15) and (X <= 25), IntToStr(X));
    Wrong := 0;
    for i := 0 to 100 do
      begin
        Last := Player.First + (Player.Last - Player.First) div 100 * i;
        if (Abs(Timeline.MomentAt(Timeline.XOf(Last)) - Last) > iif((Last > Gap.From) and (Last < Gap.Till), 400, 1) * LfsTicks) or
          (Timeline.XOf(Timeline.MomentAt(126 + i * 10)) <> 126 + i * 10) then Inc(Wrong);
      end;
    Check('... and its places are those of the time', Wrong = 0, IntToStr(Wrong));
    Player.Kinds := LfsManyMoments;
    Check('LFS''s own lines, and those of the scripts', (Player.ShownMoments.Count = 2) and
      (TLfsMoment(Player.ShownMoments[0]).Kind = mkLfs) and (TLfsMoment(Player.ShownMoments[0]).Text = 'LFS says so') and
      (TLfsMoment(Player.ShownMoments[1]).Kind = mkScript), IntToStr(Player.ShownMoments.Count));
    Player.Kinds := LfsAllMoments - LfsManyMoments;
    CheckRows(Timeline);
    Player.GoNextRace;
    Check('to the next race, with its cars', (Player.Now = RaceStart(1) + LfsTicks) and TLfsRace.Ready(Race2.Player(7)));
    Player.GoNextRace;
    Check('... the end behind the last', Player.Now = Player.Last);
    Player.GoPreviousRace;
    Check('to the beginning of the race', Player.Now = RaceStart(1) + LfsTicks);
    Player.GoPreviousRace;
    Check('... and from there to the one before', Player.Now = RaceStart(0) + LfsTicks);
    // A map that goes with the car in view, which drives a metre a second; then one dragged, or fitted to a place, does not
    Map := TLfsRaceMap.CreateParented(GetDesktopWindow);
    try
      Map.Visible := false;
      Map.SetBounds(0, 0, 400, 300);
      Map.FollowView := true;
      Map.Race := Race2;
      Player.MoveTo(RaceStart(1) + 10 * LfsTicks);
      // By the wheel, until 10 pixels are a metre
      while Map.Zoom < 9.9 do
        begin
          Middle := Map.TranslatePoint(LfsCarPoint(Race2.Player(7).Info));
          Spot := Map.ClientToScreen(Point(Round(Middle.X), Round(Middle.Y)));
          Map.Perform(WM_MOUSEWHEEL, 120 shl 16, MakeLong(Word(Spot.X), Word(Spot.Y)));
        end;
      Race2.ViewPLID := 7;
      Player.MoveTo(RaceStart(1) + 11 * LfsTicks);
      X := Round(Map.TranslatePoint(LfsCarPoint(Race2.Player(7).Info)).X);
      Check('a zoomed map has the car in view in its middle', Abs(X - 200) <= 2, IntToStr(X));
      Player.MoveTo(RaceStart(1) + 16 * LfsTicks);
      X := Round(Map.TranslatePoint(LfsCarPoint(Race2.Player(7).Info)).X);
      Check('... stays while the car is in its middle part', (X > 230) and (X <= 300), IntToStr(X));
      for i := 17 to 40 do
        begin
          Player.MoveTo(RaceStart(1) + i * LfsTicks);
          X := Round(Map.TranslatePoint(LfsCarPoint(Race2.Player(7).Info)).X);
          if (X < 100) or (X > 301) then break;
        end;
      Check('... and then goes along', (i = 41) and (X >= 295), Format('%d, %d', [i, X]));
      Map.FitTo(LfsRect(0, 0, 40, 30));
      Player.MoveTo(RaceStart(1) + 45 * LfsTicks);
      X := Round(Map.TranslatePoint(LfsPoint(20, 15)).X);
      Check('fitted to a place it stays there', Abs(X - 200) <= 2, IntToStr(X));
      Race2.ViewPLID := 8;
      Player.MoveTo(RaceStart(1) + 46 * LfsTicks);
      Race2.ViewPLID := 7;
      Player.MoveTo(RaceStart(1) + 47 * LfsTicks);
      X := Round(Map.TranslatePoint(LfsPoint(20, 15)).X);
      Check('... whoever is in view', Abs(X - 200) <= 2, IntToStr(X));
    finally
      Map.Free;
    end;
    Player.MoveTo(Gap.From - LfsTicks);
    Player.Speed := 20;
    Player.Playing := true;
    Pass(300);
    Player.Playing := false;
    Check('playing goes over the gap', (Player.Now >= Gap.Till) and (Player.Now < Gap.Till + 30 * LfsTicks),
      Format('%.1f', [(Player.Now - Gap.Till) / LfsTicks]));
    Player.MoveTo(Player.Last - 5 * LfsTicks);
    X := Race2.Player(7).Info.X;
    Player.MoveTo(Player.Last);
    Player.MoveTo(Player.Last);
    Player.MoveTo(Player.Last - 5 * LfsTicks);
    Check('the end shown again and again', Race2.Player(7).Info.X = X);
    // More is written meanwhile
    Player.MoveTo(Player.Last);
    First := Player.Moments[0];
    Count := Player.Moments.Count;
    Last := Player.Last;
    Player.Speed := 1;
    LfsClockSimulate(true);
    try
      Start;
      Race(300);
      Writer.Free;
    finally
      LfsClockSimulate(false);
    end;
    Check('what is written later is not there at once', Player.Last = Last);
    Pass(2300);
    Check('... but soon', (Player.Last > Last) and (Player.Moments.Count > Count) and (Player.Races.Count = 3) and (Player.Problem = ''),
      Format('%d, %d, %s', [Player.Moments.Count - Count, Player.Races.Count, Player.Problem]));
    Check('... behind what there was, at the same time', (Player.Moments[0] = First) and (Player.Now = Last));
    Check('... in the timeline too', Timeline.XOf(Player.Last) = 1126, IntToStr(Timeline.XOf(Player.Last)));
    if Player.Races.Count <> 3 then exit;
    Player.MoveTo(RaceStart(2) + 20 * LfsTicks);
    Check('... and is shown', TLfsRace.Ready(Race2.Player(7)) and (Abs(Race2.Player(7).Info.X / 65536 - 321) <= 1), IntToStr(Race2.Player(7).Info.X shr 16));
  finally
    Timeline.Free;
    Race2.Free;
    Player.Free;
  end;
end;

// What becomes a moment of which kind: three cars in a race, who passes whom, then the packets of the other kinds
procedure CheckKinds;
const
  Names: array[0..2] of string = ('Ann', 'Bob', 'Cid'); // PLIDs 1 to 3
var
  Writer: TLfsUIRecordingWriter;
  Player: TLfsGamePlayer;
  Car: IS_NPL;
  Moves: IS_MCI;
  Begins: IS_RST;
  Swapped: Int64;
  FileName: string;
  i, Count: Integer;

  // A packet by the first of its bytes, the others 0
  procedure Put(Kind, PLID: Byte; B4: Byte = 0; B5: Byte = 0; B6: Byte = 0; Size: Byte = 8);
  var
    Packet: TLfsBuffer;
  begin
    NewPacket(Packet, Size, Kind);
    Packet[3] := PLID;
    Packet[4] := B4;
    Packet[5] := B5;
    Packet[6] := B6;
    PutPacket(Writer, Packet, Size);
  end;

  // The cars in these places, for so many tenths of a second
  procedure Drive(Ann, Bob, Cid, Tenths: Integer);
  begin
    Moves.Info[0].Position := Ann;
    Moves.Info[1].Position := Bob;
    Moves.Info[2].Position := Cid;
    while Tenths > 0 do
      begin
        PutPacket(Writer, Moves, 4 + 3 * SizeOf(CompCar));
        LfsClockMove(LfsClockTime + 100);
        Dec(Tenths);
      end;
  end;

  procedure Race(Laps, Minutes: Byte);
  var
    i: Integer;
  begin
    Begins.RaceLaps := Laps;
    Begins.QualMins := Minutes;
    PutPacket(Writer, Begins, SizeOf(Begins));
    for i := 0 to 2 do
      begin
        Car.PLID := i + 1;
        LfsSetStr(Car.PName, Names[i]);
        PutPacket(Writer, Car, SizeOf(Car));
      end;
  end;

  procedure CheckKind(Kind: TLfsMomentKind; const Expected: string);
  var
    Text: string;
  begin
    Player.Kinds := [Kind];
    Text := StringReplace(ShownText(Player), #10, '|', [rfReplaceAll]);
    Check('the kind ' + LfsMomentNames[Kind], Text = Expected, Text);
  end;

begin
  FileName := Folder + 'kinds' + LfsUIRecordingExt;
  NewPacket(Car, SizeOf(Car), ISP_NPL);
  Car.NumP := 1;
  NewPacket(Begins, SizeOf(Begins), ISP_RST);
  LfsSetStr(Begins.Track, 'BL1');
  NewPacket(Moves, SizeOf(Moves), ISP_MCI);
  Moves.Size := (4 + 3 * SizeOf(CompCar)) div 4;
  Moves.NumC := 3;
  for i := 0 to 2 do
    Moves.Info[i].PLID := i + 1;
  Moves.Info[0].Info := CCI_FIRST;
  Moves.Info[2].Info := CCI_LAST;
  LfsClockSimulate(true);
  Player := TLfsGamePlayer.Create(nil);
  try
    Writer := TLfsUIRecordingWriter.Create;
    try
      Writer.StartFile(FileName);
      Writer.Note(rkConnect, 0, LfsUIConnectionText(Emulator));
      Race(5, 0);
      Drive(3, 2, 1, 20); // LFS still puts them on the grid
      Drive(1, 2, 3, 30);
      Begins.ReqI := 1; // an answer to a request, in the middle of the race: no other one starts
      PutPacket(Writer, Begins, SizeOf(Begins));
      Begins.ReqI := 0;
      Drive(2, 1, 3, 5); // Bob is before Ann for half a second only
      Drive(1, 2, 3, 20);
      Drive(2, 1, 3, 5); // ... and here nobody knows where he is then
      Drive(2, 0, 3, 20);
      Drive(1, 2, 3, 20);
      Swapped := LfsClockMoment.Ticks;
      Drive(2, 1, 3, 20);
      Drive(3, 1, 2, 5); // Cid passes one, half a second later the other one
      Drive(3, 2, 1, 20);
      Put(ISP_FIN, 3, 0, 0, 0, SizeOf(IS_FIN)); // rolls out behind the two
      Drive(2, 1, 3, 20);
      Put(ISP_PLL, 2, 0, 0, 0, 4); // Ann is before a car that is gone
      Drive(1, 0, 3, 20);
      // Each twice: at once it is the same
      for i := 0 to 1 do
        begin
          Put(ISP_FLG, 1, 1, 1, 3);
          Put(ISP_FLG, 1, 1, 2);
          Put(ISP_HLV, 1, 0, 0, 0, SizeOf(IS_HLV));
          Put(ISP_CRS, 1, 0, 0, 0, 4);
        end;
      Put(ISP_FLG, 1, 0, 1, 3);
      Put(ISP_HLV, 1, 2, 0, 0, SizeOf(IS_HLV)); // LFS has no such violation
      Put(ISP_HLV, 1, 4, 0, 0, SizeOf(IS_HLV));
      Put(ISP_PLA, 1, PITLANE_DT);
      Put(ISP_PIT, 1, 0, 0, 0, SizeOf(IS_PIT));
      Put(ISP_PSF, 1, 0, 40, 0, SizeOf(IS_PSF)); // 40 * 256 ms
      Put(ISP_PLA, 1, PITLANE_EXIT);
      Put(ISP_VTN, 0, 9, VOTE_RESTART);
      Put(ISP_TINY, TINY_VTC, 0, 0, 0, 4);
      Put(ISP_SMALL, SMALL_VTA, VOTE_RESTART);
      Writer.Note(rkFailed, 0, 'line 3: no');
      Race(0, 10);
      Drive(1, 2, 3, 50);
      Drive(3, 2, 1, 30); // a better lap is no pass
    finally
      Writer.Free;
    end;
    LfsClockSimulate(false);
    Player.Open(FileName);
    CheckKind(mkPass, 'Bob passes Ann for place 1|Cid passes Ann for place 2|Cid passes Bob for place 1|');
    if Player.ShownMoments.Count > 0 then
      Check('... when it was, not when it counted', TLfsMoment(Player.ShownMoments[0]).At = Swapped,
        Format('%.2f', [(TLfsMoment(Player.ShownMoments[0]).At - Swapped) / LfsTicks]));
    CheckKind(mkFlag, 'Ann has the blue flag: Cid is behind|Ann causes a yellow flag|');
    CheckKind(mkOffTrack, 'Ann leaves the road|Ann is reset|Ann is too fast in the pit lane|');
    CheckKind(mkPit, 'Ann enters the pit lane for a drive-through|Ann stops in the pits (stop 0)|' +
      'Ann has stopped for 0:10.240|Ann leaves the pit lane|');
    CheckKind(mkRace, 'Race, 5 laps on BL1|Connection 9 votes: restart|The vote is cancelled|The vote is decided: restart|' +
      'Qualifying, 10 min on BL1|');
    CheckKind(mkFault, 'line 3: no|');
    CheckKind(mkLap, '');
    Player.Kinds := LfsAllMoments;
    Count := 0;
    for i := 1 to Player.Moments.Count - 1 do
      if TLfsMoment(Player.Moments[i]).At < TLfsMoment(Player.Moments[i - 1]).At then Inc(Count);
    Check('all moments in their order', Count = 0, IntToStr(Count));
  finally
    LfsClockSimulate(false);
    Player.Free;
  end;
end;

// A run with all that can reach one recorded, then looked at
procedure CheckRecording;
const
  Secret = 'hushhush';
  Hook = 'https://127.0.0.1:9/api/v10/hooks/123456789/aBc-Token_4?thread_id=77';
  Recorded =
    'const KEY = "none"; // secret: A key'#10 +
    'const LIMIT = 3; // setting: A limit'#10 +
    'const WEB = false; // web: 127.0.0.1:9'#10 +
    'const HOOK = ""; // secret: An address'#10 +
    'const FORM = /^https:\/\/127\.0\.0\.1:9\/api\/(v\d+\/)?hooks\/\d+\/[\w-]+(\?thread_id=\d+)?$/;'#10 +
    'if (HOOK) log("the address is " + (FORM.test(HOOK) ? "right" : "wrong"));'#10 +
    'log("begins, a key of " + KEY.length + ", limit " + LIMIT + ", data (" + loadData("kept") + ")");'#10 +
    'dbExec("CREATE TABLE IF NOT EXISTS t (at TEXT DEFAULT (datetime(''now'')), n)");'#10 +
    'let n = 0;'#10 +
    'const now = () => Date.now() + " " + performance.now() + " " + new Date() + formatDateTime("hh:nn:ss");'#10 +
    'function onTimer() { log("second " + ++n + " " + now() + " " + Math.random()); }'#10 +
    'function hit(ucid, id, cflags, text) {'#10 +
    '  log("hit " + id + text);'#10 +
    '  setTimeout(() => log("later " + now()), 30 + 40 * Math.random());'#10 +
    '}'#10 +
    'function onCarUpdate(plid, x, y, speed) { sendMessage(0, "at " + x + " " + speedKmh(plid) + " " + Date.now()); }'#10 +
    'function onGauges(plid, gear) { log("gear " + gear); }'#10 +
    'function onPhysics(data) { log("rpm " + data.rpm); }'#10 +
    'function onLap(plid, time) { log(driverName(plid) + " " + time); }'#10 +
    'function onPacket(type, data) { if (type === "NCI") log("NCI " + data.slice(4)); }'#10 +
    'function onWebAnswer(name, status, text) { log("web " + name + status + text); }'#10 +
    'function onProjectMessage(project, name, data) { log(project + name + data); }'#10 +
    'function onCommand(ucid, name, text) {'#10 +
    '  if (name === "tell%N") tellProjects("ping", Date.now());'#10 +
    '  if (name === "menu%N") show(ucid, "Menu");'#10 +
    '  if (name === "web") webRequest("a", "https://127.0.0.1:9/" + KEY);'#10 +
    '  if (name === "keep") {'#10 +
    '    saveData("kept", String(n));'#10 +
    '    dbExec("INSERT INTO t (n) VALUES (?)", n);'#10 +
    '    log(JSON.stringify(dbQuery("SELECT * FROM t")) + dbQuery("SELECT datetime(''now'') AS now")[0].now);'#10 +
    '  }'#10 +
    '}'#10;
var
  Recorder: TLfsGameRecorder;
  Player: TLfsGamePlayer;
  Race2: TLfsRace;
  Recording: TLfsUIRecording;
  Item: TLfsUIRecord;
  Files: TStringList;
  Place, Text: string;
  Gauges: OutGaugePack;
  Physics: TLfsOutSimData;
  Bytes, All: AnsiString;
  Shown, Count, i: Integer;

  // The scripts' lines of the log
  function Written: string;
  var
    i: Integer;
  begin
    Result := '';
    for i := 0 to Log.Count - 1 do
      if (Copy(Log[i], 1, 4) = 'red:') or (Copy(Log[i], 1, 5) = 'blue:') or (Copy(Log[i], 1, 6) = 'green:') then
        if (Pos('Opened ', Log[i]) = 0) and (Pos('Database ', Log[i]) = 0) and (Pos('key=', LowerCase(Log[i])) = 0) and
          (Pos('Web: ', Log[i]) = 0) then Result := Result + Log[i] + #10;
  end;

begin
  MakeMulti;
  Recorder := TLfsGameRecorder.Create(nil);
  Recorder.Runner := Multi;
  Player := TLfsGamePlayer.Create(nil);
  try
    Place := Folder + 'recording' + LfsUIRecordingExt;
    Emulator.DataName := 'Here';
    Emulator.Reset;
    Emulator.AddConnection(0, 'me', 'Me');
    Emulator.AddPlayer(1, 0, 'Me', 'XFG', true);
    Group.AddLine(WriteProject('red', Recorded));
    Group.AddLine(WriteProject('blue', Recorded) + ' move=0,8');
    Text := LfsUISettingsFile(LfsUIDataFolder(Folder + 'red.lfsproj', 'Here'));
    ForceDirectories(ExtractFilePath(Text));
    LfsWriteFile(Text, AnsiString('KEY=' + Secret + #13#10'LIMIT=5'#13#10'WEB=true'#13#10'HOOK=' + Hook + #13#10));
    Multi.Shared.Folder := Folder;
    Recorder.StartIn(Place);
    Check('recording', Recorder.Recording);
    Log.Clear;
    Multi.Connect;
    Emulator.Process;
    CheckLog('... an address too', 'red: the address is right');
    CheckLog('its settings hold', 'red: begins, a key of 8, limit 5, data ()');
    Command('/i keep');
    Command('/i tellred');
    Emulator.Click(ButtonOf('hud of red'));
    Command('/i menublue');
    Emulator.TypeIn(ButtonOf('type in blue'), 'abc');
    Emulator.Process;
    FillChar(Gauges, SizeOf(Gauges), 0);
    Gauges.Gear := 4;
    Emulator.Gauges(Gauges);
    FillChar(Physics, SizeOf(Physics), 0);
    Emulator.Physics(Physics);
    for i := 1 to 20 do
      begin
        Emulator.CarUpdate([LfsEmulatorCar(1, i, 0, 50 + i)]);
        Emulator.Process;
        Pass(20);
      end;
    Emulator.Lap(1, 61234, 61234, 1);
    Command('/i run blue off');
    Command('/i run units mph');
    Pass(700);
    Command('/i run blue on');
    Multi.TypeLine('/i keep');
    Group[1].Enabled := false;
    Group[1].Enabled := true;
    // The list changes meanwhile, as in LfsUI Runner's window
    Group.AddLine(WriteProject('green', Recorded));
    Emulator.Process;
    CheckLog('one added while it is recorded runs', 'green: begins, a key of 4, limit 3, data ()');
    Group[2].Index := 0;
    Check('its number stays', (Group[0].Title = 'green') and (Multi.Runs[0].Number = 2));
    Command('/i menugreen');
    Group[2].OverlayMove := '0,16';
    Command('/i run 1 off');
    Command('/i run green');
    Emulator.Commands.ViewCar(1); // by a click on the race map: nothing a project does
    Command('/i tellgreen');
    Pass(150);
    Group[0].Free;
    Check('taken out again', (Group.ProjectCount = 2) and (Group[0].Title = 'red'));
    LfsWriteFile(Text, AnsiString('KEY=' + Secret + #13#10'WEB=true'#13#10'HOOK=' + Hook + #13#10));
    Multi.Reload;
    Check('read again, with a setting less', Pos('red: begins, a key of 8, limit 3, data (', Log.Text) > 0, Log.Text);
    Pass(1100);
    Emulator.Close;
    Emulator.Process;
    Multi.Connect;
    Emulator.Process;
    // Nobody listens at the port
    Command('/i web');
    PassUntil('red: web a0it cannot be reached');
    Command('/i keep');
    Multi.Disconnect;
    Text := Written;
    CheckLog('the web answered', 'red: web a0it cannot be reached');
    Check('everything reached them', (Pos('red: second 1 ', Text) > 0) and (Pos('blue: redping', Text) > 0) and
      (Pos('red: later ', Text) > 0) and (Pos('red: Me 61234', Text) > 0) and (Pos('red: rpm ', Text) > 0), Text);
    Check('ended with the run', not Recorder.Recording);
    Recorder.Finish;

    // One that begins in the middle of a run: what was there already is in it, without a word of anybody coming
    Text := Folder + 'second' + LfsUIRecordingExt;
    Multi.Connect;
    Emulator.Process;
    Command('/i menured');
    Emulator.CarUpdate([LfsEmulatorCar(1, 7, 0, 60)]);
    Emulator.Process;
    Pass(50);
    Shown := Emulator.Buttons.Count;
    Recorder.StartIn(Text);
    Pass(120);
    Emulator.CarUpdate([LfsEmulatorCar(1, 8, 0, 60)]);
    Emulator.Process;
    Emulator.Lap(1, 62345, 62345, 2);
    Emulator.Process;
    Recorder.Stop;
    Recorder.Finish;
    Check('a recording can end before the run', Multi.Connected and not Recorder.Recording);
    Command('/i keep');
    Race2 := TLfsRace.Create(nil);
    try
      Race2.Game := Player;
      Race2.UpdateInterval := 0;
      Player.Open(Text);
      Check('one begun in a run has the screens of then', (Shown > 2) and (Player.Screen.Count = Shown) and (Player.Watched = 'Me'),
        Format('%d of %d, %s', [Player.Screen.Count, Shown, Player.Watched]));
      Player.MoveTo(Player.Last);
      Check('... the cars and the track', TLfsRace.Ready(Race2.Player(1)) and (Race2.Track = 'BL1') and
        (Race2.Player(1).Info.X = 8 shl 16), Race2.Track);
      Text := '';
      for i := 0 to Player.Moments.Count - 1 do
        Text := Text + TLfsMoment(Player.Moments[i]).Text + #10;
      Check('... the projects'' names, and only what came then', (Pos('red,blue', Player.Projects.CommaText) = 1) and
        (Pos('Me: 1:02.345, lap 2', Text) > 0) and (Pos('/i keep', Text) = 0) and (Pos('joins', Text) = 0) and
        (Pos('connects', Text) = 0), Player.Projects.CommaText + ' ' + Text);
    finally
      Race2.Free;
    end;
    Player.Close;
    Multi.Disconnect;
    Recording := TLfsUIRecording.Create(Place);
    try
      All := '';
      repeat
        Item := Recording.Next;
        if Item = nil then break;
        All := All + Item.Data + #10;
        Item.Free;
      until false;
    finally
      Recording.Free;
    end;
    Check('no secret in it', (Length(All) > 1000) and (Pos(AnsiString(Secret), All) = 0) and (Pos('Token_4', All) = 0));
    // By itself: a file for each connection, none while there is none
    Recorder.Folder := Folder + 'always';
    Recorder.AutoRecord := true;
    Recorder.OnLog := Log.Line;
    Log.Clear;
    Multi.Connect;
    Emulator.Process;
    Check('it begins with the connection', Recorder.Recording and (Pos('Recorded in ' + Folder + 'always\Here\', Log.Text) > 0),
      Log.Text);
    Emulator.Close;
    Emulator.Process;
    Check('... ends as LFS is gone', not Recorder.Recording);
    Multi.Connect;
    Emulator.Process;
    Check('... and goes on as it is back', Recorder.Recording);
    Multi.Disconnect;
    Recorder.Finish;
    Files := TStringList.Create;
    try
      LfsFindFiles(Folder + 'always\Here\*' + LfsUIRecordingExt, Files);
      Check('... in the file of the day', not Recorder.Recording and (Files.Count = 1), Files.CommaText);
      Player.Open(Files[0]);
      Count := 0;
      for i := 0 to Player.Moments.Count - 1 do
        if TLfsMoment(Player.Moments[i]).Text = 'Connected to LFS' then Inc(Count);
      Check('... that has both runs', (Player.Problem = '') and (Count = 2) and (Player.Projects.CommaText = 'red,blue'),
        Format('%d %s', [Count, Player.Projects.CommaText]));
      Player.Close;
    finally
      Files.Free;
    end;
    LfsWriteFile(Folder + 'nofolder', 'a file where the folder is to be');
    Recorder.Folder := Folder + 'nofolder';
    Log.Clear;
    Multi.Connect;
    Emulator.Process;
    Check('without a place for it the run goes on', Multi.Connected and not Recorder.Recording and
      (Pos('Not recorded, tried again: ', Log.Text) > 0), Log.Text);
    Recorder.Folder := Folder + 'always';
    LfsClockSimulate(true); // as after a while
    try
      Emulator.Lap(1, 60000, 60000, 1);
      Emulator.Process;
      Check('... and it is tried again', Recorder.Recording);
    finally
      LfsClockSimulate(false);
    end;
    // Switched while the run goes on
    Recorder.AutoRecord := false;
    Check('switched off it ends, the run goes on', Multi.Connected and not Recorder.Recording);
    Multi.Disconnect;
    Multi.Connect;
    Emulator.Process;
    Check('... and the next connection is not recorded', Multi.Connected and not Recorder.Recording);
    Log.Clear;
    Recorder.AutoRecord := true;
    Check('switched on it begins at once', Recorder.Recording and (Pos('Recorded in ', Log.Text) > 0), Log.Text);
    Recorder.AutoRecord := false;
    Recorder.Start;
    Multi.Disconnect;
    Multi.Connect;
    Emulator.Process;
    Check('one of Start ends with its connection', Multi.Connected and not Recorder.Recording);
    Multi.Disconnect;
    Recorder.Finish;
    Check('the game is followed', Emulator.Tap <> nil);
    Recorder.Runner := nil;
    Check('... until it is linked no more', (Emulator.Tap = nil) and (Multi.Tap = nil));
    CheckPlayer(Place);
    CheckByHand;
    CheckIncident;
    CheckIncidentWatch;
    CheckContacts;
    CheckDay;
    CheckKinds;
    // Of several blocks: the last one is lost
    Bytes := LfsFileBytes(Folder + 'kinds' + LfsUIRecordingExt);
    LfsWriteFile(Place, Copy(Bytes, 1, Length(Bytes) - 40));
    Player.Open(Place);
    Check('one cut short is shown as far as it goes', (Player.Problem = '') and (Player.Moments.Count > 10),
      IntToStr(Player.Moments.Count));
    Player.Close;
    LfsWriteFile(Place, 'something else, long enough to be one');
    Text := '';
    try
      Player.Open(Place);
    except
      on E: Exception do Text := E.Message;
    end;
    Check('another file', (Pos('no recording', Text) > 0) and not Player.Active, Text);
  finally
    Recorder.Free;
    Player.Free;
    FreeAndNil(Multi);
    Emulator.DataName := '';
  end;
end;

// A form freed while its runner is connected: its components go from the last to the first, the game before the runner
procedure CheckFormFreed;
var
  Form: TComponent;
  Runner: TLfsUIProjectRunner;
begin
  Form := TComponent.Create(nil);
  try
    Runner := TLfsUIProjectRunner.Create(Form);
    TBetween.Create(Form).FRunner := Runner;
    Runner.Game := TLfsGameEmulator.Create(Form);
    Runner.Runnable := Group;
    Check('a runner and its game on one form', Runner.Connect);
    Runner.Game.Process;
  finally
    Form.Free;
  end;
end;

// The game freed while they run, then another one in its place
procedure CheckGameFreed;
var
  StandIn: TLfsGameEmulator;
begin
  Group.Clear;
  Multi := TLfsUIProjectRunner.Create(nil);
  Multi.Runnable := Group;
  Multi.Game := Emulator;
  Group.AddLine('two.lfsproj', Folder);
  Group.Add('').Enabled := false;
  Group.SaveList(Folder + 'saved.lfsgroup');
  Check('one without a file is not written', LfsFileText(Folder + 'saved.lfsgroup') = Folder + 'two.lfsproj'#13#10);
  Multi.Connect;
  Emulator.Process;
  CheckShown('it runs', 'hud of two');
  Check('the car packets are asked for by the race', (AF_ISF_MCI in Emulator.AskedFlags) and not (AF_ISF_MCI in Emulator.Flags));
  FreeAndNil(Emulator);
  Check('without its game it ends', not Multi.Connected and not Multi.Waiting and (Multi.RunningCount = 0));
  MakeEmulator;
  Multi.Game := Emulator;
  Check('on another one it connects', Multi.Connect);
  Emulator.Process;
  CheckShown('... and runs', 'hud of two');

  // Another one in its place for a while, and its own freed meanwhile
  Multi.Race := Race;
  StandIn := TLfsGameEmulator.Create(nil);
  try
    Multi.TakeStandIn(StandIn);
    Check('a stand-in ends the run and has its settings', not Emulator.Active and Multi.HasStandIn and (Multi.Game = StandIn) and
      (StandIn.Prefix = '!') and (StandIn.FollowerCount = 2) and (Emulator.FollowerCount = 0));
    Multi.DropStandIn;
    Check('... the own ones are back', not Multi.HasStandIn and (Multi.Game = Emulator) and (StandIn.FollowerCount = 0) and
      (Emulator.FollowerCount = 2));
    Multi.TakeStandIn(StandIn);
    FreeAndNil(Emulator);
    Multi.DropStandIn;
    Check('... or none, when it was freed', (Multi.Game = nil) and (Race.Game = nil) and (StandIn.FollowerCount = 0));
  finally
    StandIn.Free;
  end;
  CheckFormFreed;
  MakeEmulator;
  Multi.Game := Emulator;
  Multi.Connect;
end;

// Projects of a group: read from a form file and written, one taken out, moved, given another project
procedure CheckGroupItems;
const
  Form = 'object Group1: TLfsUIProjectGroup'#13#10'  Projects = <'#13#10'    item'#13#10 +
    '      FileName = ''one.lfsproj'''#13#10'      OverlayMove = ''0,8'''#13#10'    end'#13#10'    item'#13#10 +
    '      FileName = ''two.lfsproj'''#13#10'      Enabled = False'#13#10'    end>'#13#10'end'#13#10;
var
  Read: TLfsUIProjectGroup;
  Alone: TLfsUIProject;

  function Names: string;
  var
    i: Integer;
  begin
    Result := '';
    for i := 0 to Read.ProjectCount - 1 do
      Result := Result + Read[i].Title + ' ';
  end;

  // The group read from Text, or written into it
  function Streamed(const Text: string): string;
  var
    AsText, Bytes: TStringStream;
    Memory: TMemoryStream;
  begin
    AsText := TStringStream.Create(Text);
    Bytes := TStringStream.Create('');
    Memory := TMemoryStream.Create;
    try
      if Text <> '' then
        begin
          ObjectTextToBinary(AsText, Memory);
          Memory.Position := 0;
          Memory.ReadComponent(Read);
        end
      else
        begin
          Memory.WriteComponent(Read);
          Memory.Position := 0;
          ObjectBinaryToText(Memory, Bytes);
        end;
      Result := Bytes.DataString;
    finally
      Memory.Free;
      Bytes.Free;
      AsText.Free;
    end;
  end;

begin
  Read := TLfsUIProjectGroup.Create(nil);
  Alone := TLfsUIProject.Create(nil);
  try
    Streamed(Form);
    Check('a group read from a form file', (Names = 'one two ') and (Read[0].OverlayMove = '0,8') and
      not Read[1].Enabled and (Read[1].Group = Read), Names);
    Check('... and written as it was', Streamed('') = Form, Streamed(''));
    Read.Projects.Add;
    Read.Projects[2].FileName := 'three.lfsproj';
    Read.Projects[2].Index := 0;
    Check('an entry more, moved', (Names = 'three one two ') and (Read[0].Index = 0), Names);
    Alone.LoadFromFile(Folder + 'two.lfsproj');
    Check('a project loaded is run as it is', (Alone.FileName = Folder + 'two.lfsproj') and not Alone.ReadAtRun);
    Alone.Clear;
    Alone.FileName := Folder + 'three.lfsproj';
    Check('one whose file is set is read, now and as it runs', Alone.ReadAtRun and
      (Alone.FullName = Folder + 'three.lfsproj') and (Alone.Screens.Count > 0));
    Alone.LoadFromFile(Alone.FullName);
    Check('... and stays so, read again', Alone.ReadAtRun);
    Alone.LoadFromFile(Folder + 'two.lfsproj');
    Check('... until another one is loaded', not Alone.ReadAtRun);
    Read.Projects[1].Project := Alone;
    Check('one of the form in the place of its own', (Read.ProjectCount = 3) and (Read[1] = Alone) and
      (Alone.Group = Read) and (Read.Projects[1].Project = Alone) and (Read.Projects[0].Project = nil), Names);
    Read.Projects[1].Free;
    Check('an entry taken out: that one is left', (Names = 'three two ') and (Alone.Group = nil), Names);
    Read[0].Free;
    Check('a project freed: its entry goes', (Names = 'two ') and (Read.Projects.Count = 1), Names);
  finally
    Alone.Free;
    Read.Free;
  end;
end;

// Each control as the IDE puts it on a form: made without a parent, then placed, saved and loaded again
procedure CheckDropped;
const
  Palette: array[0..11] of TControlClass = (TLfsRaceMap, TLfsRadar, TLfsRace3D, TLfsUIDesigner, TLfsUIInspector, TLfsUITreeView,
    TLfsUIScriptEdit, TLfsTimeline, TLfsMomentList, TLfsScreenView, TLfsLogView, TLfsSplitPanel);
var
  Form, Loaded: TForm;
  Control: TControl;
  Stream: TMemoryStream;
  Told: string;
  i: Integer;
begin
  for i := 0 to High(Palette) do
    begin
      Told := '';
      Form := TForm.CreateNew(nil);
      Loaded := TForm.CreateNew(nil);
      Stream := TMemoryStream.Create;
      try
        try
          Control := Palette[i].Create(Form);
          Control.Parent := Form;
          Control.Name := 'Dropped1';
          if Control is TWinControl then TWinControl(Control).HandleNeeded;
          Stream.WriteComponent(Form);
          Stream.Position := 0;
          RegisterClass(TPersistentClass(Palette[i]));
          Stream.ReadComponent(Loaded);
          Control := Loaded.FindComponent('Dropped1') as TControl;
          if Control is TWinControl then TWinControl(Control).HandleNeeded;
          if (Control = nil) or (Control.Parent <> Loaded) then Told := 'it is not on the form';
        except
          on E: Exception do Told := E.Message;
        end;
        Check(Palette[i].ClassName + ' dropped on a form, saved and loaded', Told = '', Told);
      finally
        Stream.Free;
        Loaded.Free;
        Form.Free;
      end;
    end;
end;

type
  TDesigned = class(TComponent); // for its SetDesigning

// A TLfsSplitPanel: its panes' places, split and removed, a bar dragged, saved and loaded
procedure CheckSplitPanel;
var
  Form, Loaded: TForm;
  Panel, Second, Third, Again: TLfsSplitPanel;
  Inside: TPanel;
  Stream: TMemoryStream;

  // Each pane's place along the bars and its size
  function Places(Panel: TLfsSplitPanel): string;
  var
    i: Integer;
  begin
    Result := '';
    for i := 0 to High(Panel.Panes) do
      with Panel.Panes[i] do
        if Panel.Split = lsVertical then
          Result := Result + Format('%d+%d ', [Left, Width])
        else
          Result := Result + Format('%d+%d ', [Top, Height]);
  end;

  procedure CheckPlaces(const Name: string; Panel: TLfsSplitPanel; const Wanted: string);
  begin
    Check('split panel: ' + Name, Places(Panel) = Wanted, Places(Panel));
  end;

  procedure Drag(X, NewX: Integer);
  begin
    Panel.Perform(WM_LBUTTONDOWN, MK_LBUTTON, MakeLong(X, 50));
    Panel.Perform(WM_MOUSEMOVE, MK_LBUTTON, MakeLong(NewX, 50));
    Panel.Perform(WM_LBUTTONUP, 0, MakeLong(NewX, 50));
  end;

  procedure DoubleClick(X: Integer);
  begin
    Panel.Perform(WM_LBUTTONDBLCLK, MK_LBUTTON, MakeLong(X, 50));
    Panel.Perform(WM_LBUTTONUP, 0, MakeLong(X, 50));
  end;

  // Two panes, each closed and opened by the bar between them, whichever takes the rest
  procedure CheckAllWays(Split: TLfsSplit);
  const
    Names: array[TLfsSplit] of string = ('side by side: ', 'one under the other: ');
  var
    Two: TLfsSplitPanel;

    procedure Bar(Place, NewPlace: Integer; const Name, Wanted: string);

      function At(Place: Integer): Integer;
      begin
        if Split = lsVertical then Result := MakeLong(Place, 50) else Result := MakeLong(50, Place);
      end;

    begin
      Two.Perform(WM_LBUTTONDOWN, MK_LBUTTON, At(Place));
      Two.Perform(WM_MOUSEMOVE, MK_LBUTTON, At(NewPlace));
      Two.Perform(WM_LBUTTONUP, 0, At(NewPlace));
      CheckPlaces(Names[Split] + Name, Two, Wanted);
    end;

  begin
    Two := TLfsSplitPanel.Create(Form);
    try
      Two.SetBounds(0, 0, 404, 404);
      Two.Parent := Form;
      Two.HandleNeeded;
      Two.SplitPane(Split);
      Bar(202, 390, 'the last one closed, which had the rest', '0+392 396+0 ');
      Bar(398, 398, 'a click opens it as it was', '0+200 204+200 ');
      Bar(202, 390, 'closed again', '0+392 396+0 ');
      Bar(398, 300, 'dragged open, the bar follows the mouse', '0+294 298+106 ');
      Bar(296, 5, 'the first one closed', '0+0 12+392 ');
      Bar(5, 5, 'opened as it was', '0+294 298+106 ');
      Two.Panes[0].Align := alClient;
      Two.Panes[1].PaneSize := 110;
      Bar(292, 390, 'the first one has the rest, the last one closed', '0+392 396+0 ');
      Bar(398, 398, 'that opened', '0+290 294+110 ');
      Bar(292, 5, 'the first one closed, which has the rest', '0+0 12+392 ');
      Bar(5, 105, 'and dragged open', '0+108 112+292 ');
    finally
      Two.Free;
    end;
  end;

  // Four panes, as the debug panes of LfsUI Studio: each bar closes the one before it and the one after it, a click opens it
  procedure CheckFour(Split: TLfsSplit);
  const
    Total = 435;
    Given = 110;
  var
    Four, Pane: TLfsSplitPanel;
    Before, Told: string;
    Bar, After, i: Integer;

    // Where a pane begins and ends
    function Edge(Pane: TLfsSplitPanel; Finish: boolean): Integer;
    begin
      if Split = lsVertical then Result := Pane.Left + Ord(Finish) * Pane.Width else Result := Pane.Top + Ord(Finish) * Pane.Height;
    end;

    procedure Mouse(Place, NewPlace: Integer);

      function At(Place: Integer): Integer;
      begin
        if Split = lsVertical then Result := MakeLong(Place, 50) else Result := MakeLong(50, Place);
      end;

    begin
      Four.Perform(WM_LBUTTONDOWN, MK_LBUTTON, At(Place));
      if NewPlace <> Place then Four.Perform(WM_MOUSEMOVE, MK_LBUTTON, At(NewPlace));
      Four.Perform(WM_LBUTTONUP, 0, At(NewPlace));
    end;

  begin
    for Bar := 0 to 2 do
      for After := 0 to 1 do
        begin
          Four := TLfsSplitPanel.Create(Form);
          try
            Four.SetBounds(0, 0, Total, Total);
            Four.Parent := Form;
            Four.HandleNeeded;
            Four.SplitPane(Split);
            Four.Panes[1].SplitPane(Split);
            Four.Panes[2].SplitPane(Split);
            for i := 0 to 2 do
              Four.Panes[i].PaneSize := Given;
            Before := Places(Four);
            Pane := Four.Panes[Bar + After];
            if After = 0 then
              Mouse(Edge(Four.Panes[Bar], true) + 2, Edge(Four.Panes[Bar], false) + 3)
            else
              Mouse(Edge(Four.Panes[Bar], true) + 2, Total - 3);
            Told := '';
            for i := 0 to 3 do
              if Four.Panes[i].Closed then Told := Told + IntToStr(i);
            Check(Format('split panel: four, %d, bar %d to %d: that pane closed', [Ord(Split), Bar, After]),
              Told = IntToStr(Bar + After), Before + '/ ' + Places(Four) + '/ ' + Told);
            Mouse(Edge(Pane, false) + 3, Edge(Pane, false) + 3);
            Check(Format('split panel: four, %d, bar %d to %d: open as it was', [Ord(Split), Bar, After]), not Pane.Closed and
              (Edge(Pane, true) - Edge(Pane, false) = Pane.PaneSize) or (Places(Four) = Before), Before + '/ ' + Places(Four));
          finally
            Four.Free;
          end;
        end;
  end;

begin
  Form := TForm.CreateNew(nil);
  Loaded := TForm.CreateNew(nil);
  Stream := TMemoryStream.Create;
  try
    Panel := TLfsSplitPanel.Create(Form);
    Panel.Name := 'Panel1';
    Panel.SetBounds(0, 0, 404, 200);
    Panel.Parent := Form;
    Panel.HandleNeeded;
    Inside := TPanel.Create(Form);
    Inside.Name := 'Inside1';
    Inside.SetBounds(290, 10, 100, 20);
    Inside.Anchors := [akTop, akRight];
    Inside.Parent := Panel;

    Second := Panel.SplitPane(lsVertical);
    Second.Name := 'Second1';
    CheckPlaces('halved', Panel, '0+200 204+200 ');
    Check('split panel: what was in it is in the first pane', Inside.Parent = Panel.Panes[0], Inside.Parent.Name);
    Check('split panel: split already', Panel.SplitPane(lsVertical) = nil);
    Third := Panel.Panes[0].SplitPane(lsVertical);
    CheckPlaces('the same way again: a neighbour, in its place', Panel, '0+98 102+98 204+200 ');
    Check('split panel: the new one is between them', (Panel.Panes[1] = Third) and (Panel.Panes[2] = Second));

    Drag(100, 150);
    CheckPlaces('a bar dragged', Panel, '0+148 152+98 254+150 ');
    Panel.Panes[1].AutoSnap := false;
    Drag(150, 1000);
    CheckPlaces('no further than the others'' MinSize', Panel, '0+336 340+30 374+30 ');
    Drag(338, 102);
    CheckPlaces('and back: the next one has its size again', Panel, '0+100 104+98 206+198 ');
    Drag(50, 90);
    CheckPlaces('beside the bars nothing is dragged', Panel, '0+100 104+98 206+198 ');

    Panel.Width := 200;
    CheckPlaces('less room', Panel, '0+100 104+62 170+30 ');
    Panel.Width := 404;
    CheckPlaces('room again', Panel, '0+100 104+98 206+198 ');
    Third.Visible := false;
    Check('split panel: one hidden, the last takes its room', (Second.Left = 104) and (Second.Width = 300), Places(Panel));
    Third.Visible := true;
    CheckPlaces('shown again', Panel, '0+100 104+98 206+198 ');
    Third.Width := 50;
    CheckPlaces('a size set', Panel, '0+100 104+50 158+246 ');

    // Now panes with windows, which are moved in one go
    Second.HandleNeeded;
    Third.HandleNeeded;
    Second.SplitPane(lsHorizontal);
    CheckPlaces('the other way: two in it', Second, '0+98 102+98 ');
    Third.Name := 'Third1';
    Stream.WriteComponent(Form);
    Stream.Position := 0;
    RegisterClasses([TLfsSplitPanel, TPanel]);
    Stream.ReadComponent(Loaded);
    with Loaded.FindComponent('Panel1') as TLfsSplitPanel do
      begin
        HandleNeeded;
        Width := 504;
      end;
    CheckPlaces('saved and loaded, then wider', Loaded.FindComponent('Panel1') as TLfsSplitPanel, '0+100 104+50 158+346 ');

    Second.Panes[1].RemovePane;
    Check('split panel: one of two removed, it is not split', Second.Panes = nil);
    Third.RemovePane;
    CheckPlaces('one of three removed', Panel, '0+100 104+300 ');
    Second.RemovePane;
    Check('split panel: the last one left gives back what it has', (Panel.Panes = nil) and (Inside.Parent = Panel) and
      (Inside.Left = 290), IntToStr(Inside.Left));
    Panel.SplitPane(lsHorizontal);
    CheckPlaces('split anew, one under the other', Panel, '0+98 102+98 ');
    Panel.Split := lsVertical;
    CheckPlaces('turned', Panel, '0+202 206+198 ');

    // The middle one of three takes the rest
    Third := Panel.Panes[1].SplitPane(lsVertical);
    Second := Panel.Panes[1];
    Second.Align := alClient;
    Panel.Panes[0].PaneSize := 100;
    Third.PaneSize := 80;
    CheckPlaces('the middle one takes the rest', Panel, '0+100 104+216 324+80 ');
    Drag(322, 302);
    CheckPlaces('the bar after it sizes the last one', Panel, '0+100 104+196 304+100 ');
    Drag(102, 122);
    CheckPlaces('the bar before it the first one', Panel, '0+120 124+176 304+100 ');
    Second.AutoSnap := false;
    Drag(302, 0);
    CheckPlaces('no further than its MinSize', Panel, '0+120 124+30 158+246 ');
    Second.AutoSnap := true;
    Drag(156, 390);
    CheckPlaces('below its MinSize the last one is closed, a strip left', Panel, '0+120 124+268 396+0 ');
    Check('split panel: closed, with the size it had', Third.Closed and (Third.PaneSize = 246), IntToStr(Third.PaneSize));
    Drag(402, 390);
    CheckPlaces('not open before its MinSize', Panel, '0+120 124+268 396+0 ');
    DoubleClick(402);
    CheckPlaces('a double click on its bar: open as it was', Panel, '0+120 124+30 158+246 ');
    DoubleClick(122);
    CheckPlaces('and closed, the first one', Panel, '0+0 12+142 158+246 ');
    Drag(5, 5);
    CheckPlaces('a click on its strip opens it', Panel, '0+120 124+30 158+246 ');
    DoubleClick(122);
    Drag(10, 122);
    CheckPlaces('dragged open', Panel, '0+120 124+30 158+246 ');
    // In the IDE: closed there too, and in the form file with its size
    Third.Name := 'Last1';
    Panel.Name := 'Panel2';
    TDesigned(Form).SetDesigning(true);
    Check('split panel: in the IDE the left button is for the bars, the right one is not',
      (Panel.Perform(CM_DESIGNHITTEST, MK_LBUTTON, MakeLong(156, 50)) = 1) and
      (Panel.Perform(CM_DESIGNHITTEST, MK_RBUTTON, MakeLong(156, 50)) = 0));
    Drag(156, 390);
    CheckPlaces('closed in the IDE', Panel, '0+120 124+268 396+0 ');
    Stream.Clear;
    Stream.WriteComponent(Form);
    TDesigned(Form).SetDesigning(false);
    Stream.Position := 0;
    FreeAndNil(Loaded);
    Loaded := TForm.CreateNew(nil);
    Stream.ReadComponent(Loaded);
    Again := Loaded.FindComponent('Panel2') as TLfsSplitPanel;
    Again.HandleNeeded;
    Again.Realign;
    CheckPlaces('closed in the form file', Again, '0+120 124+268 396+0 ');
    Again.Panes[2].Closed := false;
    CheckPlaces('and open as it was', Again, '0+120 124+30 158+246 ');
    Third.Closed := false;
    Panel.Panes[0].AutoSnap := false;
    Drag(122, 5);
    CheckPlaces('without AutoSnap no smaller than its MinSize', Panel, '0+30 34+120 158+246 ');
    DoubleClick(32);
    CheckPlaces('nor closed by a double click', Panel, '0+30 34+120 158+246 ');
    Drag(32, 122);
    Second.Closed := true;
    CheckPlaces('the one with the rest closed: the last open one has it', Panel, '0+120 124+0 136+268 ');
    Third.Closed := true;
    CheckPlaces('and the first one', Panel, '0+380 384+0 396+0 ');
    Panel.Panes[0].Closed := true;
    Check('split panel: the last one open is not closed', Panel.Panes[2].Width = 380, Places(Panel));
    Panel.Panes[0].Closed := false;
    Third.Closed := false;
    Second.Closed := false;
    CheckPlaces('all open as they were', Panel, '0+120 124+30 158+246 ');
    CheckAllWays(lsVertical);
    CheckAllWays(lsHorizontal);
    CheckFour(lsVertical);
    CheckFour(lsHorizontal);
    Drag(156, 302);
    Panel.Width := 200;
    CheckPlaces('less room, the last one gives way', Panel, '0+120 124+30 158+42 ');
    Check('split panel: the size to be kept is the one given', Third.PaneSize = 100, IntToStr(Third.PaneSize));
    Panel.Width := 504;
    CheckPlaces('wider: the middle one has it', Panel, '0+120 124+276 404+100 ');
    Third.Visible := false;
    CheckPlaces('the last one hidden', Panel, '0+120 124+380 404+100 ');
    Third.Visible := true;
    Second.Visible := false;
    Check('split panel: the one with the rest hidden: the last one has it', (Third.Left = 124) and (Third.Width = 380), Places(Panel));
    Second.Visible := true;
    CheckPlaces('all shown', Panel, '0+120 124+276 404+100 ');
    Panel.BorderWidth := 5;
    CheckPlaces('with a border', Panel, '0+120 124+266 394+100 ');
    Panel.ScaleBy(2, 1);
    CheckPlaces('twice the size, its bars too', Panel, '0+240 248+542 798+200 ');
  finally
    Stream.Free;
    Loaded.Free;
    Form.Free;
  end;
end;

// A recording's word on LFS's folder: one of this computer is taken, one of another computer is not even looked at
procedure CheckRecordedFolder;
var
  Lines: TStringList;

  function Folder(const Name: string): string;
  begin
    LfsUIReadConnection(LfsToUtf8('Version=10'#13#10'LfsFolder=' + Name), Lines);
    Result := Lines.Values['LfsFolder'];
  end;

begin
  Lines := TStringList.Create;
  try
    Check('a recording''s folder of LFS', Folder('C:\LFS') = 'C:\LFS');
    Check('... none of another computer', (Folder('\\server\lfs') = '') and (Folder(' //server/lfs') = '') and
      (Lines.Values['Version'] = '10'), Lines.CommaText);
    Check('... nor behind one of this computer', (Folder('C:\LFS'#13#10'lfsfolder=\\server\lfs') = 'C:\LFS') and
      (Lines.Count = 2), Lines.CommaText);
  finally
    Lines.Free;
  end;
end;

// What a runner takes: a project alone, one of a form that comes into a group, and either freed while it runs
procedure CheckRunnable;
var
  Alone: TLfsUIProject;

  function Gone: boolean;
  begin
    Emulator.Process;
    Result := (Multi.RunCount = 0) and (Emulator.Buttons.Count = 0) and Multi.Connected;
  end;

begin
  Multi.Disconnect;
  Group.Clear;
  Alone := TLfsUIProject.Create(nil);
  try
    Alone.LoadFromFile(Folder + 'two.lfsproj');
    Multi.Runnable := Alone;
    Check('a project alone runs', Multi.Connect and (Multi.RunCount = 1));
    Emulator.Process;
    CheckShown('... with its HUD', 'hud of two');
    Alone.Enabled := false;
    Emulator.Process;
    Check('... off', (Emulator.Buttons.Count = 0) and (Multi.Runs[0].State = 'off'), Multi.Runs[0].State);
    Alone.Enabled := true;
    Emulator.Process;
    CheckShown('... and on again', 'hud of two');
    Multi.Runnable := Group;
    Check('another list in its place: it ends', Gone);
    Alone.Group := Group;
    Emulator.Process;
    CheckShown('in a group it runs again', 'hud of two');
    Group.AddLine('three.lfsproj move=0,20', Folder);
    Emulator.Process;
    CheckShown('... and one more beside it', 'hud of three');
    Group[1].Index := 0;
    Check('they change places', (Alone.Index = 1) and (Multi.Runs[1].Project = Alone));
    FreeAndNil(Group);
    Check('the group freed: they end', Gone and (Multi.Runnable = nil));
    Check('... the one that is not its own is left', (Alone.Group = nil) and (Alone.Script.Count > 0));
    Multi.Runnable := Alone;
    Emulator.Process;
    CheckShown('it runs alone once more', 'hud of two');
    Multi.Switches := false;
    Emulator.TypeLine('/i run two off');
    Emulator.Process;
    CheckShown('nobody can switch it: it stays', 'hud of two');
    Multi.RetryInterval := 0;
    Emulator.Close;
    Emulator.Process;
    Check('LFS gone: it does not wait for it', not Multi.Connected and not Multi.Waiting);
    Multi.LogNames := false;
    Multi.OnLog := Log.Line;
    Log.Clear;
    Check('... and is connected again when told to', Multi.Connect);
    Emulator.Process;
    Check('the log without its name', (Log.Count > 0) and (Pos('two: ', Log.Text) = 0) and
      (Pos('Connected to LFS', Log.Text) > 0), Log.Text);
    FreeAndNil(Alone);
    Check('... freed as it runs: it ends', Gone and (Multi.Runnable = nil));
  finally
    Alone.Free;
  end;
end;

// A drawing is painted as it was at the screen's refresh, which can be before it was moved
procedure CheckDrawing;
var
  Drawing: TLfsUIDrawing;
begin
  Drawing := TLfsUIDrawing.Create('dial', 10, 20);
  try
    Drawing.Move(dvX, 50, 1000, 0, 0);
    Check('moved at once: there, also for a moment before', (Drawing.Values[dvX, 999.5] = 50) and
      (Drawing.Values[dvX, 1000] = 50));
    Drawing.Move(dvX, 90, 2000, 100, 0);
    Check('... on its way: not begun, half of it, there', (Drawing.Values[dvX, 1999] = 50) and
      (Drawing.Values[dvX, 2050] = 70) and (Drawing.Values[dvX, 2100] = 90));
  finally
    Drawing.Free;
  end;
end;

// A button shows its text at every size, narrow and tall ones too: an arrow, white on red
procedure CheckButtonText;
var
  Button: TLfsButton;
  Bitmap: TBitmap;
  Width, Height, x, y, Ink: Integer;
  Row: PByteArray;
  Missing: string;
begin
  Missing := '';
  Button := TLfsButton.Create(false);
  try
    Button.Text := LfsWideToText(WideChar($25B2));
    for Width := 4 to 12 do
      for Height := 5 to 40 do
        begin
          Button.Width := Width;
          Button.Height := Height;
          Bitmap := TBitmap.Create;
          try
            // As on a screen of 1280 x 720 pixels
            Bitmap.PixelFormat := pf24bit;
            Bitmap.Width := 6 * Width;
            Bitmap.Height := Round(3.6 * Height);
            Bitmap.Canvas.Brush.Color := clRed;
            Bitmap.Canvas.FillRect(Rect(0, 0, Bitmap.Width, Bitmap.Height));
            LfsDrawButton(Bitmap.Canvas, Rect(0, 0, Bitmap.Width, Bitmap.Height), 3.6, Button);
            Ink := 0;
            for y := 0 to Bitmap.Height - 1 do
              begin
                Row := Bitmap.ScanLine[y];
                for x := 0 to Bitmap.Width - 1 do
                  if Row[3 * x + 1] > 60 then Inc(Ink); // its green
              end;
            if Ink < 6 then Missing := Missing + Format(' %dx%d', [Width, Height]);
          finally
            Bitmap.Free;
          end;
        end;
  finally
    Button.Free;
  end;
  Check('a button shows its text at every size', Missing = '', Missing);
end;

// The designer shows where the units begin and end across, without its grid too, but not in a preview
procedure CheckUnitBounds;
const
  Widths: array[0..1] of Integer = (800, 300); // wider than 16:9, narrower
var
  Form: TForm;
  Designer: TLfsUIDesigner;
  i: Integer;

  // The columns of the units' ends are lines from the top to the bottom
  function Drawn: boolean;
  var
    Bitmap: TBitmap;
    R: TRect;
    y: Integer;
  begin
    Bitmap := TBitmap.Create;
    try
      Bitmap.Width := Designer.ClientWidth;
      Bitmap.Height := Designer.ClientHeight;
      Designer.PaintTo(Bitmap.Canvas.Handle, 0, 0);
      R := Designer.ToPixels(Rect(0, 0, LfsUIScreenUnits, LfsUIScreenUnits));
      R.Right := Min(R.Right, Designer.ClientWidth - Designer.ScreenPadding - 1); // the screen's last column
      Result := true;
      for y := R.Top + 1 to R.Bottom - 2 do
        Result := Result and (Bitmap.Canvas.Pixels[R.Left, y] = Designer.GridColor) and
          (Bitmap.Canvas.Pixels[R.Right, y] = Designer.GridColor);
    finally
      Bitmap.Free;
    end;
  end;

begin
  Form := TForm.CreateNew(nil);
  try
    Designer := TLfsUIDesigner.Create(Form);
    Designer.BorderStyle := bsNone;
    Designer.Parent := Form;
    Designer.HandleNeeded;
    Designer.AspectRatio := arAuto;
    for i := 0 to High(Widths) do
      begin
        Designer.SetBounds(0, 0, Widths[i], 216);
        Designer.GridSize := 10;
        Check(Format('the units'' ends are drawn, %d x 216', [Widths[i]]), Drawn);
        Designer.GridSize := 1;
        Check('... without the grid too', Drawn);
      end;
    Designer.Preview := true;
    Check('... not in a preview', not Drawn);
  finally
    Form.Free;
  end;
end;

// LFS's screen in a control: in a shape of its own, or in the control's (arAuto), which it fills
procedure CheckScreenShape;
const
  Sizes: array[0..2] of TPoint = ((X: 400; Y: 300), (X: 300; Y: 400), (X: 480; Y: 290));
var
  Form: TForm;
  View: TLfsScreenView;
  R: TRect;
  Good: boolean;
  i: Integer;

  function Filled: boolean;
  begin
    R := View.ToPixels(Rect(0, 0, LfsUIScreenUnits, LfsUIScreenUnits));
    Result := EqualRect(R, Rect(View.ScreenPadding, View.ScreenPadding, View.ClientWidth - View.ScreenPadding,
      View.ClientHeight - View.ScreenPadding));
  end;

begin
  Form := TForm.CreateNew(nil);
  try
    View := TLfsScreenView.Create(Form);
    View.Parent := Form;
    View.HandleNeeded;
    View.SetBounds(0, 0, 400, 300);
    Good := not Filled;
    Check('a screen of 16:9 leaves room in a control of 4:3', Good and (R.Left = 0) and (R.Top > 0),
      Format('%d, %d to %d, %d', [R.Left, R.Top, R.Right, R.Bottom]));
    View.AspectRatio := arAuto;
    for i := 0 to High(Sizes) do
      begin
        View.SetBounds(0, 0, Sizes[i].X, Sizes[i].Y);
        Good := Filled;
        Check(Format('... with arAuto it fills one of %d x %d', [Sizes[i].X, Sizes[i].Y]), Good,
          Format('%d, %d to %d, %d', [R.Left, R.Top, R.Right, R.Bottom]));
      end;
    View.Zoom := 3;
    View.ZoomToFit;
    Check('... and again after a zoom', Filled);
    Check('... to its edges, its ground is the screen''s', EqualRect(R, View.ClientRect) and (View.Brush.Color = View.ScreenColor));
    View.ScreenPadding := 10;
    Check('... but for a padding', Filled and (R.Left = 10));
    Check('... its ground is the colour round the screen then', View.Brush.Color = View.Color);
    // Wider than 16:9 the units stay in the middle, as in LFS
    View.SetBounds(0, 0, 800, 216);
    R := View.ToPixels(Rect(0, 0, LfsUIScreenUnits, LfsUIScreenUnits));
    Check('... a wide one has its units in the middle 16:9', (Abs((R.Right - R.Left) / (R.Bottom - R.Top) - 16 / 9) < 0.02) and
      (Abs(R.Left + R.Right - View.ClientWidth) <= 2), Format('%d to %d', [R.Left, R.Right]));
    View.SetBounds(0, 0, 10, 10);
    Check('... and a tiny one is no error', View.ToPixels(Rect(0, 0, LfsUIScreenUnits, LfsUIScreenUnits)).Bottom > 0);
  finally
    Form.Free;
  end;
end;

procedure TShop.Started(Sender: TObject; Session: TLfsUISession);
begin
  Log.Add('event: started');
  Session['cash'] := '5';
end;

procedure TShop.Ended(Sender: TObject; Session: TLfsUISession);
begin
  Log.Add('event: ended');
end;

procedure TShop.Shown(Sender: TObject; Session: TLfsUISession; Screen: TLfsUIScreen);
begin
  Log.Add('event: shown ' + Screen.Name);
end;

procedure TShop.Hidden(Sender: TObject; Session: TLfsUISession; Screen: TLfsUIScreen);
begin
  Log.Add('event: hidden ' + Screen.Name);
end;

procedure TShop.Clicked(Sender: TObject; Session: TLfsUISession; Button: TLfsButton; CFlags: Byte);
begin
  Log.Add('event: clicked ' + Button.Text);
end;

procedure TShop.Typed(Sender: TObject; Session: TLfsUISession; Button: TLfsButton; const Text: string);
begin
  Log.Add('event: typed ' + Text);
end;

procedure TShop.Asked(Sender: TObject; Session: TLfsUISession; const Name: string; var Value: string; var Found: boolean);
begin
  Found := Name = 'open';
  if Found then Value := 'always';
end;

procedure TShop.Commanded(Sender: TObject; Session: TLfsUISession; const Command, Params: string; var Handled: boolean);
begin
  Log.Add('event: command ' + Command + ' ' + Params);
  Handled := Params = 'not now';
end;

procedure TShop.Buy(Sender: TLfsButton; UCID, CFlags: Byte);
begin
  Log.Add('method: buy ' + IntToStr(Sender.ClickID));
end;

procedure TShop.Pay(Sender: TLfsButton; UCID: Byte; const Text: string);
begin
  Log.Add('method: pay ' + Text);
end;

// Screens without a script, by a program's own events and methods
procedure CheckNoScript;
const
  Screens =
    '<project><value name="price" value="3"/>' +
    '<screen name="Hud" kind="overlay" autoshow="1"><ui>' +
    '<element type="text" id="200" left="0" top="0" width="40" height="8" bstyle="32" text="{cash} of {price}, {open}"/>' +
    '</ui></screen>' +
    '<screen name="Shop" kind="menu" command="shop"><ui>' +
    '<element type="button" id="1" left="0" top="40" width="40" height="8" bstyle="43" text="buy" onclick="Buy; set:cash=2"/>' +
    '<element type="button" id="2" left="0" top="50" width="40" height="8" bstyle="43" text="pay" typein="9" ontype="Pay"/>' +
    '<element type="button" id="3" left="0" top="60" width="40" height="8" bstyle="43" text="more" onclick="goto:More"/>' +
    '</ui></screen>' +
    '<screen name="More" kind="menu"><ui>' +
    '<element type="button" id="1" left="0" top="40" width="40" height="8" bstyle="43" text="steal" onclick="Steal"/>' +
    '<element type="button" id="2" left="0" top="50" width="40" height="8" bstyle="43" text="back" onclick="back"/>' +
    '</ui></screen></project>';
var
  Shop: TShop;
  Own: TLfsUIProject;
begin
  Multi.Disconnect;
  Shop := TShop.Create(nil);
  try
    Own := TLfsUIProject.Create(Shop);
    Own.LoadFromXML(Screens);
    Multi.OnSessionStart := Shop.Started;
    Multi.OnSessionEnd := Shop.Ended;
    Multi.OnShow := Shop.Shown;
    Multi.OnHide := Shop.Hidden;
    Multi.OnClick := Shop.Clicked;
    Multi.OnType := Shop.Typed;
    Multi.OnPlaceholder := Shop.Asked;
    Multi.OnCommand := Shop.Commanded;
    Multi.Runnable := Own;
    Log.Clear;
    Multi.Connect;
    Emulator.Process;
    CheckLog('no script: the session starts', 'event: started');
    CheckShown('... its values, the project''s, and one asked for', '5 of 3, always');
    Own.Value['price'] := '4';
    Emulator.Process;
    CheckShown('a value changed: shown', '5 of 4, always');
    Command('/i shop not now');
    CheckLog('a command', 'event: command shop not now');
    CheckShown('... handled: no menu', 'buy', false);
    Command('/i shop');
    CheckLog('... else its menu', 'event: shown Shop');
    Emulator.Click(ButtonOf('buy'));
    Emulator.Process;
    CheckLog('a click calls the owner''s method', 'method: buy 1');
    CheckLog('... then the event', 'event: clicked buy');
    CheckShown('... and sets a value', '2 of 4, always');
    Emulator.TypeIn(ButtonOf('pay'), '7');
    Emulator.Process;
    CheckLog('a text typed likewise', 'method: pay 7');
    CheckLog('... the event', 'event: typed 7');
    Emulator.Click(ButtonOf('more'));
    Emulator.Process;
    CheckShown('goto: the other menu', 'steal');
    CheckLog('... in the place of the first', 'event: hidden Shop');
    Emulator.Click(ButtonOf('steal'));
    Emulator.Process;
    CheckLog('a method there is not', 'Button 1 calls Steal, which the script does not have');
    Own.Screens.Find('More').Free;
    Emulator.Process;
    CheckShown('a screen deleted while it is shown goes', 'steal', false);
    CheckShown('... the menu under it is back', 'buy');
    Check('found by its session', (Multi.Runs[0].SessionCount = 1) and Multi.Runs[0].Find(0).Showing('Shop'));
    Multi.Runs[0].CloseMenus(255);
    Emulator.Process;
    CheckShown('menus closed: the HUD stays', '2 of 4, always');
    CheckShown('... alone', 'buy', false);
    Multi.Disconnect;
    CheckLog('the session ends', 'event: ended');
    Check('... none is left', Multi.Runs[0].SessionCount = 0);
  finally
    Shop.Free;
  end;
end;

var
  Temp: array[0..MAX_PATH] of Char;
begin
  CoInitialize(nil);
  GetTempPath(MAX_PATH, Temp);
  Folder := Temp + Format('LfsMultiTest%d\', [GetCurrentProcessId]);
  // Of a run that was ended from outside, whose number Windows gave again
  LfsDeleteFolder(Folder);
  ForceDirectories(Folder);
  Log := TLog.Create;
  Race := TLfsRace.Create(nil);
  MakeEmulator;
  try
    MakeMulti;
    CheckIDs;
    CheckDrawing;
    CheckButtonText;
    CheckScreenShape;
    CheckUnitBounds;
    CheckRun;
    CheckTimers;
    CheckWatchOnly;
    CheckPacketFields;
    CheckList;
    CheckSettings;
    CheckSettingCommands;
    CheckSettingsMenu;
    CheckLfsFiles;
    CheckServers;
    CheckDataCopy;
    CheckLayouts;
    CheckRecording;
    CheckGameFreed;
    CheckGroupItems;
    CheckRecordedFolder;
    CheckDropped;
    CheckSplitPanel;
    CheckRunnable;
    CheckNoScript;
  finally
    Multi.Free;
    Group.Free;
    Emulator.Free;
    Race.Free;
    Log.Free;
    LfsDeleteFolder(Folder);
  end;
  Writeln(Failures, ' failed');
  ExitCode := Failures;
end.
