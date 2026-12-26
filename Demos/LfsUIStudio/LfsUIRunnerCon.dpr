program LfsUIRunnerCon;

{$APPTYPE CONSOLE}
// Its icon (made by .icons\build.ps1) and manifest, and the product version LfsUI Runner Console shares with LfsUI
// Studio and LfsUI Runner (LfsUIVersion.rc, built by build.ps1)
{$R LfsUIRunnerCon.res}
{$R LfsUIRunnerConVersion.res}

uses
  Windows,
  SysUtils,
  ActiveX,
  LfsTypes,
  LfsUIRunner_dmMain in 'LfsUIRunner_dmMain.pas' {dmMain: TDataModule};

const
  CLOSE_TIMEOUT = 5000; // Windows ends the process about 5 s after a close anyway

var
  StopEvent: THandle; // set by the handler: the main thread stops waiting
  DoneEvent: THandle; // set by the main thread when it has cleaned up

// Runs on a thread of its own when Ctrl+C, Ctrl+Break or the console's close box is used,
// or at log off and shut down
function ConsoleCtrlHandler(CtrlType: DWORD): BOOL; stdcall;
begin
  SetEvent(StopEvent);
  // A close, log off or shut down ends the process as soon as the handler returns:
  // wait for the main thread to free the data module (closing the connection) first
  if (CtrlType = CTRL_CLOSE_EVENT) or (CtrlType = CTRL_LOGOFF_EVENT) or
     (CtrlType = CTRL_SHUTDOWN_EVENT) then
    WaitForSingleObject(DoneEvent, CLOSE_TIMEOUT);
  Result := True; // handled: Ctrl+C and Ctrl+Break do not end the process at once
end;

// The keys pressed in the console since the last call: R reloads the projects, L lists them, 1 to 9 switch one, D the
// debug log, Q stops (as Ctrl+C); every other input (other keys, key releases, the mouse, focus, resizing) read and
// dropped. By their virtual key codes: the same keys whatever the keyboard layout.
procedure ReadKeys(Input: THandle);
var
  Rec: TInputRecord;
  Count, Read: DWORD;
begin
  while GetNumberOfConsoleInputEvents(Input, Count) and (Count > 0) do
    begin
      if not ReadConsoleInput(Input, Rec, 1, Read) or (Read = 0) then exit;
      if (Rec.EventType = KEY_EVENT) and Rec.Event.KeyEvent.bKeyDown then
        case Rec.Event.KeyEvent.wVirtualKeyCode of
          Ord('R'): dmMain.Reload;
          Ord('D'): dmMain.DebugLog := not dmMain.DebugLog;
          Ord('L'): dmMain.ListProjects;
          Ord('1')..Ord('9'): dmMain.Switch(Rec.Event.KeyEvent.wVirtualKeyCode - Ord('1'));
          VK_NUMPAD1..VK_NUMPAD9: dmMain.Switch(Rec.Event.KeyEvent.wVirtualKeyCode - VK_NUMPAD1);
          Ord('Q'): SetEvent(StopEvent);
        end;
    end;
end;

// Waits until Ctrl+C or Q, handling the keys pressed in the console (its input, CONIN$, whatever the standard input
// is: a program started with its output redirected may get its parent's input) and the messages the components post
// meanwhile; without a console, the messages only
procedure WaitForStop;
var
  Handles: array[0..1] of THandle;
  Count: DWORD;
  Signalled: DWORD;
begin
  Handles[0] := StopEvent;
  Handles[1] := CreateFile('CONIN$', GENERIC_READ or GENERIC_WRITE, FILE_SHARE_READ or FILE_SHARE_WRITE, nil,
    OPEN_EXISTING, 0, 0);
  if Handles[1] <> INVALID_HANDLE_VALUE then Count := 2 else Count := 1;
  repeat
    Signalled := MsgWaitForMultipleObjects(Count, Handles, False, INFINITE, QS_ALLINPUT);
    if Signalled = WAIT_OBJECT_0 + Count then
      LfsDispatchMessages
    else if (Count = 2) and (Signalled = WAIT_OBJECT_0 + 1) then
      ReadKeys(Handles[1]);
  until (Signalled = WAIT_OBJECT_0) or (Signalled = WAIT_FAILED) or (WaitForSingleObject(StopEvent, 0) = WAIT_OBJECT_0);
  if Count = 2 then CloseHandle(Handles[1]);
end;

begin
  // The project's screens are XML, read through MSXML: COM on the main thread, which a console
  // program gets from no Application.Initialize
  CoInitialize(nil);
  StopEvent := CreateEvent(nil, True, False, nil);
  DoneEvent := CreateEvent(nil, True, False, nil);
  SetConsoleCtrlHandler(@ConsoleCtrlHandler, True);
  dmMain := TdmMain.Create(nil);
  try
    dmMain.LfsUIProjectTest1.StopEvent := StopEvent;
    // Start sets the exit code: 1 when there is no project to run, a test's the checks that failed
    if dmMain.Start then
      begin
        WriteLine('Keys: R reload, L list, 1-9 a project on/off, D debug log on/off, Q or Ctrl+C quit');
        WaitForStop;
      end;
  finally
    dmMain.Free;
    SetEvent(DoneEvent);
  end;
  // The events are not closed: the handler may still be waiting on DoneEvent; they close
  // with the process
end.

