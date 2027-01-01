{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsClock;

{$INCLUDE .\LfsDefines.inc}

// The time a project's run goes by: the script's onTimer and Date, the LFS Emulator's drivers, a test's wait. It is
// Windows', or, while a test asks for it (LfsClockSimulate), one that stands still until LfsClockMove takes it to the
// next timer that is due: hours of a test pass in the time their events take. Of the main thread only.
// What is drawn, saved or logged goes by Windows' time as ever.

interface

uses
  Windows, Messages, SysUtils, Classes, Contnrs, Math, LfsTypes;

const
  LfsTicks = 100000; // TLfsClockMoment's in a second

type
  // A moment of a recording (LfsUIRecording)
  TLfsClockMoment = record
    Ticks: Int64; // LfsClockTicks, as LfsTicks a second: hundredths of a ms
    Shift: Int64; // ms from them to LfsClockTime
    Zone: Int64; // ms from that to this computer's time
  end;

  // A TTimer by this clock, or with RealTime by Windows' time in any case. It needs no screen (LfsNewWindow)
  TLfsTimer = class(TComponent)
  private
    FWindow: HWND;
    FDue: Double; // LfsClockTime of the next OnTimer, while it is simulated
    FEnabled: boolean;
    FInterval: Cardinal;
    FRealTime: boolean;
    FOnTimer: TNotifyEvent;
    procedure Start;
    procedure SetEnabled(const Value: boolean);
    procedure SetInterval(const Value: Cardinal);
    procedure SetRealTime(const Value: boolean);
    procedure Tick;
    procedure WndProc(var Message: TMessage);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    property Enabled: boolean read FEnabled write SetEnabled;
    property Interval: Cardinal read FInterval write SetInterval; // ms
    property RealTime: boolean read FRealTime write SetRealTime;
    property OnTimer: TNotifyEvent read FOnTimer write FOnTimer;
  end;

  // Frames for what moves on the screen, in step with it: OnFrame once a refresh of the screen, on a faster one than
  // FrameRate once every few of them, always as many. A TTimer cannot: it runs on Windows' grid of some 16 ms, one step or
  // two apart. Every one of them runs with the same refresh, one after the other.
  TLfsFrameTimer = class
  private
    FFrameRate: Word;
    FTime: Double;
    FOnFrame: TNotifyEvent;
    procedure SetFrameRate(const Value: Word);
    procedure Refreshed(const Time: Double);
    function GetTime: Double;
  public
    constructor Create(OnFrame: TNotifyEvent);
    destructor Destroy; override;
    // About as many frames a second, 0 (as created): none
    property FrameRate: Word read FFrameRate write SetFrameRate;
    // The time to draw at (LfsSeconds): the frame's, however late it is drawn; without a recent one the time now
    property Time: Double read GetTime;
  end;

  // Tells what comes many times in a row: Again is true for a text that came less than Quiet ms before, Time in ms.
  // Each time counts, so that one that goes on and on is no news until it has stopped for so long; with FromFirst only the
  // time it was news counts, and it is again after Quiet ms. Of more than some hundred texts the oldest are forgotten
  TLfsRepeats = class
  private
    FQuiet: Double;
    FFromFirst: boolean;
    FTexts: TObjectList; // of those of the last Quiet ms, the oldest first
  public
    constructor Create(const Quiet: Double; FromFirst: boolean = false);
    destructor Destroy; override;
    function Again(const Text: string; const Time: Double): boolean;
    procedure Clear;
  end;

// Seconds of a clock that is exact to less than a microsecond, for the time between two calls; on any thread
function LfsSeconds: Double;

// A timer by Windows' time, for what is drawn or done at the screen: switched off, OnTimer every Interval ms once on
function LfsNewTimer(Owner: TComponent; OnTimer: TNotifyEvent; Interval: Cardinal = 1000): TLfsTimer;

// The time in ms since 1970 (UTC), as JavaScript's Date.now(), and as this computer's date and time
function LfsClockTime: Double;
function LfsClockNow: TDateTime;
// ms of the same clock for the time between two calls: Windows' time set to another does not change them
function LfsClockTicks: Double;

// On: from now on the time only moves by LfsClockMove; off: it is Windows' again
procedure LfsClockSimulate(Value: boolean);
function LfsClockSimulated: boolean;
// The simulated time moved on to the next timer due until Stop (LfsClockTime's ms), whose OnTimer runs: true; or, with
// none, to Stop: false
function LfsClockMove(const Stop: Double): boolean;
// The time now. Windows' time set to another meanwhile gives another Shift, seen within a second
function LfsClockMoment: TLfsClockMoment;
// This computer's date and time at a moment
function LfsClockDate(const Moment: TLfsClockMoment): TDateTime;

implementation

const
  MSecsPerSec = 1000;
  UnixDays = 25569; // the TDateTime of 1970-01-01
  WM_LFS_FRAME = WM_USER + 1;

type
  // Waits for each refresh of the screen and tells the main thread, where the frame timers run
  TFrameThread = class(TThread)
  private
    FWindow: HWND;
    FFlush: function: HResult; stdcall; // DwmFlush: returns with the next refresh
    FTime: Double; // of the refresh told; the main thread's while FPosted
    FPosted: boolean; // told, not taken yet: a refresh meanwhile is left out
    procedure WndProc(var Message: TMessage);
  protected
    procedure Execute; override;
  public
    constructor Create;
    destructor Destroy; override;
  end;

var
  Frequency: Int64; // of QueryPerformanceCounter
  FrameTimers: TList; // those with a FrameRate
  FrameThread: TFrameThread; // while there are any
  Timers: TList; // every TLfsTimer
  Simulated: boolean;
  Ticks: Double; // LfsClockTicks while it is
  Shift: Double; // ms from the ticks to LfsClockTime, none while it is simulated
  Zone: Double; // ... from that to this computer's time
  NextLook: Double; // the ticks at which LfsClockMoment looks again whether Windows' time was set
function LfsNewTimer(Owner: TComponent; OnTimer: TNotifyEvent; Interval: Cardinal): TLfsTimer;
begin
  Result := TLfsTimer.Create(Owner);
  Result.RealTime := true;
  Result.Interval := Interval;
  Result.OnTimer := OnTimer;
end;

function WindowsTime(Local: boolean): Double;
var
  T: TSystemTime;
begin
  if Local then GetLocalTime(T) else GetSystemTime(T);
  Result := Round((SystemTimeToDateTime(T) - UnixDays) * MSecsPerDay);
end;

{ TLfsRepeats }

const
  MostRepeats = 500; // a script can write another text at each car update

type
  TRepeat = class
    Text: string;
    Time: Double;
  end;

constructor TLfsRepeats.Create(const Quiet: Double; FromFirst: boolean);
begin
  inherited Create;
  FQuiet := Quiet;
  FFromFirst := FromFirst;
  FTexts := TObjectList.Create;
end;

destructor TLfsRepeats.Destroy;
begin
  FTexts.Free;
  inherited;
end;

function TLfsRepeats.Again(const Text: string; const Time: Double): boolean;
var
  Item: TRepeat;
  i: Integer;
begin
  while (FTexts.Count > 0) and (Time - TRepeat(FTexts[0]).Time >= FQuiet) do
    FTexts.Delete(0);
  i := FTexts.Count - 1;
  while (i >= 0) and (TRepeat(FTexts[i]).Text <> Text) do
    Dec(i);
  Result := i >= 0;
  if Result and FFromFirst then exit;
  if Result then
    FTexts.Move(i, FTexts.Count - 1)
  else
    begin
      if FTexts.Count >= MostRepeats then FTexts.Delete(0);
      Item := TRepeat.Create;
      Item.Text := Text;
      FTexts.Add(Item);
    end;
  TRepeat(FTexts.Last).Time := Time;
end;

procedure TLfsRepeats.Clear;
begin
  FTexts.Clear;
end;

function LfsClockTime: Double;
begin
  if Simulated then Result := Int(Ticks) else Result := WindowsTime(false);
end;

function LfsClockNow: TDateTime;
begin
  if Simulated then Result := UnixDays + (LfsClockTime + Zone) / MSecsPerDay else Result := Now;
end;

function LfsClockTicks: Double;
begin
  if Simulated then Result := Ticks else Result := LfsSeconds * 1000;
end;

function LfsClockSimulated: boolean;
begin
  Result := Simulated;
end;

// Shift and Zone, so that at Ticks it is Windows' time
procedure SetByWindows(const Ticks: Double);
var
  Now: Double;
begin
  Now := WindowsTime(false);
  Shift := Now - Int(Ticks);
  // Minutes: the two are read one after the other
  Zone := Round((WindowsTime(true) - Now) / 60000) * 60000;
end;

function LfsClockMoment: TLfsClockMoment;
const
  LookEvery = 1000; // ms
  WasSet = 500; // ms Windows' time is off by when it was set: less is only its clock put right little by little
var
  Now: Double;
begin
  Now := LfsClockTicks;
  if not Simulated and (Now >= NextLook) then
    begin
      if (NextLook = 0) or (Abs(Now + Shift - WindowsTime(false)) > WasSet) then SetByWindows(Now);
      NextLook := Now + LookEvery;
    end;
  Result.Ticks := Trunc(Now * (LfsTicks div MSecsPerSec));
  Result.Shift := Round(Shift);
  Result.Zone := Round(Zone);
end;
function LfsClockDate(const Moment: TLfsClockMoment): TDateTime;
begin
  Result := UnixDays + (Moment.Ticks div (LfsTicks div MSecsPerSec) + Moment.Shift + Moment.Zone) / MSecsPerDay;
end;

procedure LfsClockSimulate(Value: boolean);
var
  i: Integer;
begin
  if Value = Simulated then exit;
  Ticks := WindowsTime(false);
  SetByWindows(Ticks);
  Shift := 0;
  NextLook := 0;
  Simulated := Value;
  for i := 0 to Timers.Count - 1 do
    if not TLfsTimer(Timers[i]).RealTime then TLfsTimer(Timers[i]).Start;
end;

function LfsClockMove(const Stop: Double): boolean;
var
  i: Integer;
  Next: TLfsTimer;
begin
  Next := nil;
  for i := 0 to Timers.Count - 1 do
    with TLfsTimer(Timers[i]) do
      if FEnabled and not FRealTime and (FDue <= Stop) and ((Next = nil) or (FDue < Next.FDue)) then Next := TLfsTimer(Timers[i]);
  Result := Assigned(Next);
  if not Result then
    begin
      Ticks := Max(Ticks, Stop);
      exit;
    end;
  Ticks := Max(Ticks, Next.FDue);
  Next.FDue := Next.FDue + Max(1, Next.Interval);
  Next.Tick;
end;

function LfsSeconds: Double;
var
  Count: Int64;
begin
  QueryPerformanceCounter(Count);
  Result := Count / Frequency;
end;

{ TFrameThread }

constructor TFrameThread.Create;
begin
  FWindow := LfsNewWindow(WndProc);
  @FFlush := LfsDllFunction('dwmapi.dll', 'DwmFlush');
  inherited Create(false);
  Priority := tpHigher; // it only waits
end;

destructor TFrameThread.Destroy;
begin
  inherited; // ends it
  Classes.DeallocateHWnd(FWindow);
end;

procedure TFrameThread.Execute;
const
  Pause = 15; // ms between two frames where there is no refresh to wait for
  Shortest = 0.002; // seconds between two refreshes; sooner: it did not wait
var
  Last: Double;
begin
  Last := LfsSeconds;
  while not Terminated do
    begin
      if not Assigned(FFlush) or Failed(FFlush) or (LfsSeconds - Last < Shortest) then Sleep(Pause);
      Last := LfsSeconds;
      if FPosted then continue;
      FTime := Last;
      FPosted := true;
      if not PostMessage(FWindow, WM_LFS_FRAME, 0, 0) then FPosted := false;
    end;
end;

procedure TFrameThread.WndProc(var Message: TMessage);
var
  Time: Double;
  i: Integer;
begin
  if Message.Msg <> WM_LFS_FRAME then
    begin
      Message.Result := DefWindowProc(FWindow, Message.Msg, Message.WParam, Message.LParam);
      exit;
    end;
  Time := FTime;
  FPosted := false;
  // An OnFrame can switch timers off
  for i := FrameTimers.Count - 1 downto 0 do
    if i < FrameTimers.Count then TLfsFrameTimer(FrameTimers[i]).Refreshed(Time);
end;

{ TLfsFrameTimer }

constructor TLfsFrameTimer.Create(OnFrame: TNotifyEvent);
begin
  inherited Create;
  FOnFrame := OnFrame;
end;

destructor TLfsFrameTimer.Destroy;
begin
  FrameRate := 0;
  inherited;
end;

procedure TLfsFrameTimer.SetFrameRate(const Value: Word);
begin
  if Value = FFrameRate then exit;
  if FFrameRate = 0 then FrameTimers.Add(Self);
  FFrameRate := Value;
  if FFrameRate = 0 then FrameTimers.Remove(Self);
  if FrameTimers.Count = 0 then
    FreeAndNil(FrameThread)
  else if FrameThread = nil then
    FrameThread := TFrameThread.Create;
end;

// A refresh up to a quarter of a frame early counts: they are never exactly as far apart as the frames
procedure TLfsFrameTimer.Refreshed(const Time: Double);
begin
  if (Time - FTime) * FFrameRate < 0.75 then exit;
  FTime := Time;
  FOnFrame(Self);
end;

function TLfsFrameTimer.GetTime: Double;
const
  Recent = 0.05; // seconds
begin
  Result := LfsSeconds;
  if (FFrameRate > 0) and (Result - FTime < Recent) then Result := FTime;
end;

{ TLfsTimer }

constructor TLfsTimer.Create(AOwner: TComponent);
begin
  inherited;
  FInterval := 1000;
  FWindow := LfsNewWindow(WndProc);
  Timers.Add(Self);
end;

destructor TLfsTimer.Destroy;
begin
  if Assigned(Timers) then Timers.Remove(Self);
  if FWindow <> 0 then Classes.DeallocateHWnd(FWindow); // Windows' timer too
  inherited;
end;

// A whole interval from now to the next OnTimer
procedure TLfsTimer.Start;
begin
  FDue := LfsClockTime + FInterval;
  KillTimer(FWindow, 1);
  if FEnabled and (FInterval > 0) and (FRealTime or not Simulated) and (SetTimer(FWindow, 1, FInterval, nil) = 0) then
    RaiseLastOSError;
end;

procedure TLfsTimer.SetEnabled(const Value: boolean);
begin
  if Value = FEnabled then exit;
  FEnabled := Value;
  Start;
end;

procedure TLfsTimer.SetInterval(const Value: Cardinal);
begin
  if Value = FInterval then exit;
  FInterval := Value;
  Start;
end;

procedure TLfsTimer.SetRealTime(const Value: boolean);
begin
  if Value = FRealTime then exit;
  FRealTime := Value;
  Start;
end;

procedure TLfsTimer.Tick;
begin
  if Assigned(FOnTimer) then FOnTimer(Self);
end;

procedure TLfsTimer.WndProc(var Message: TMessage);
begin
  if Message.Msg <> WM_TIMER then
    Message.Result := DefWindowProc(FWindow, Message.Msg, Message.WParam, Message.LParam)
  else
    try
      Tick;
    except
      if Assigned(ApplicationHandleException) then ApplicationHandleException(Self) else raise;
    end;
end;

initialization
  QueryPerformanceFrequency(Frequency);
  Timers := TList.Create;
  FrameTimers := TList.Create;

finalization
  FreeAndNil(FrameThread);
  FreeAndNil(FrameTimers);
  FreeAndNil(Timers);

end.
