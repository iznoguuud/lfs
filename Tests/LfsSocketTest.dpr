program LfsSocketTest;

// Tests of the connection itself (LfsSocket, LfsInSim, LfsOutGauge), which the LFS Emulator (LfsEmulator) goes past:
// this program listens on a free port of this computer and answers a TLfsInSim over TCP and a TLfsOutGauge over UDP,
// its packets whole, cut in two and several at once; the connection closed by the other side, and none to connect to.
// Prints PASS / FAIL per check; the exit code is the number of failures. dcc32 -U..\Source LfsSocketTest.dpr

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, WinSock, InSim, LfsTypes, LfsSocket, LfsInSim, LfsOut, LfsOutGauge,
  LfsTestChecks in 'LfsTestChecks.pas';

type
  // What the components tell
  TEvents = class
    Version: string;
    Laps: string; // the PLIDs of the IS_LAPs, in order
    OnLap: procedure; // called in the event of the next one
    Errors: Integer;
    Disconnects: Integer;
    Found: string; // what Reach told
    Gear: Integer;
    procedure Connected(Sender: TObject; Packet: IS_VER);
    procedure Disconnected(Sender: TObject);
    procedure Reached(Sender: TObject; Reached: boolean);
    procedure Error(Sender: TObject; const ErrorMessage: string);
    procedure Packet(Sender: TObject; const PacketType: Byte; const Packet);
    procedure Gauges(Sender: TObject; const Packet: OutGaugePack);
  end;

procedure TEvents.Connected(Sender: TObject; Packet: IS_VER);
begin
  Version := LfsStr(Packet.Version);
end;

procedure TEvents.Disconnected(Sender: TObject);
begin
  Inc(Disconnects);
end;

procedure TEvents.Reached(Sender: TObject; Reached: boolean);
begin
  if Reached then Found := Found + 'yes ' else Found := Found + 'no ';
end;

procedure TEvents.Error(Sender: TObject; const ErrorMessage: string);
begin
  Inc(Errors);
end;

procedure TEvents.Packet(Sender: TObject; const PacketType: Byte; const Packet);
var
  Meanwhile: procedure;
  Text: string;
begin
  if PacketType <> ISP_LAP then exit;
  Text := IntToStr(IS_LAP(Packet).PLID) + ' ';
  Laps := Laps + Text;
  Meanwhile := OnLap;
  OnLap := nil;
  if not Assigned(Meanwhile) then exit;
  Meanwhile;
  if IntToStr(IS_LAP(Packet).PLID) + ' ' <> Text then Laps := Laps + 'changed ';
end;

procedure TEvents.Gauges(Sender: TObject; const Packet: OutGaugePack);
begin
  Gear := Packet.Gear;
end;

var
  Events: TEvents;
  InSim1: TLfsInSim;
  OutGauge1: TLfsOutGauge;
  Listener, Lfs: TSocket; // LFS's side
  Buffer: array[0..255] of Byte;

// The components' packets for Ms milliseconds
procedure Pass(Ms: Cardinal);
var
  Start: Cardinal;
begin
  Start := GetTickCount;
  repeat
    LfsDispatchMessages;
    Sleep(5);
  until GetTickCount - Start >= Ms;
end;

function LocalAddr(Port: Integer): TSockAddr;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.sin_family := AF_INET;
  Result.sin_port := htons(Port);
  Result.sin_addr.S_addr := inet_addr('127.0.0.1');
end;

// A socket on a free port of this computer, its number in Port
function OpenSocket(Kind: Integer; out Port: Integer): TSocket;
var
  Addr: TSockAddr;
  Size: Integer;
begin
  Result := socket(PF_INET, Kind, IPPROTO_IP);
  Addr := LocalAddr(0);
  Size := SizeOf(Addr);
  bind(Result, Addr, Size);
  getsockname(Result, Addr, Size);
  Port := ntohs(Addr.sin_port);
end;

procedure SendGauges(Port: Integer);
var
  Sender: TSocket;
  Addr: TSockAddr;
  Packet: OutGaugePack;
  Own: Integer;
begin
  Sender := OpenSocket(SOCK_DGRAM, Own);
  Addr := LocalAddr(Port);
  FillChar(Packet, SizeOf(Packet), 0);
  Packet.Gear := 4;
  sendto(Sender, Packet, SizeOf(Packet), 0, Addr, SizeOf(Addr));
  closesocket(Sender);
end;

const
  Piece = 5; // bytes of the packet cut
var
  Ver: IS_VER;
  Laps: array[1..8] of IS_LAP;
  Port, Count, i: Integer;
  Cone: ObjectInfo;
  Start: Cardinal;
  Free: TSocket;

// In the event of a packet: LFS sends on (the rest of Laps[4], and the others) and a message loop runs, as in a script
// paused in the debugger or a dialog
procedure SendMeanwhile;
begin
  send(Lfs, TLfsBuffer(Pointer(@Laps[4])^)[Piece], 5 * SizeOf(IS_LAP) - Piece, 0);
  Pass(100);
end;

begin
  Events := TEvents.Create;
  InSim1 := TLfsInSim.Create(nil);
  OutGauge1 := TLfsOutGauge.Create(nil);
  try
    InSim1.OnConnect := Events.Connected;
    InSim1.OnDisconnect := Events.Disconnected;
    InSim1.OnError := Events.Error;
    InSim1.OnPacket := Events.Packet;
    InSim1.IName := 'SocketTest';

    // Connecting: the program's IS_ISI
    Listener := OpenSocket(SOCK_STREAM, Port);
    listen(Listener, 1);
    InSim1.Address := '127.0.0.1'; // without one it would be the LFS running here
    InSim1.Port := Port;
    InSim1.Active := true;
    Check('connects', InSim1.Active);
    Lfs := accept(Listener, nil, nil);
    Count := recv(Lfs, Buffer, SizeOf(IS_ISI), 0);
    Check('IS_ISI sent', (Count = SizeOf(IS_ISI)) and (Buffer[0] * 4 = Count) and (Buffer[1] = ISP_ISI),
      IntToStr(Count));
    Check('IS_ISI names the program', LfsStr(IS_ISI(Pointer(@Buffer)^).IName) = 'SocketTest');

    // A packet cut in two; what the program answers it with
    FillChar(Ver, SizeOf(Ver), 0);
    InSim1.SetHeader(ISP_VER, Ver, SizeOf(Ver));
    LfsSetStr(Ver.Version, '0.8B');
    send(Lfs, Ver, Piece, 0);
    Pass(100);
    Check('a piece of a packet waits', Events.Version = '', Events.Version);
    send(Lfs, TLfsBuffer(Pointer(@Ver)^)[Piece], SizeOf(Ver) - Piece, 0);
    Pass(100);
    Check('the rest completes it', Events.Version = '0.8B', Events.Version);
    Count := recv(Lfs, Buffer, SizeOf(Buffer), 0);
    Check('the car updates asked for', (Count = SizeOf(IS_SMALL)) and (Buffer[1] = ISP_SMALL) and
      (Buffer[3] = SMALL_NLI), IntToStr(Count));

    // Three packets and a piece of a fourth at once
    FillChar(Laps, SizeOf(Laps), 0);
    for i := 1 to High(Laps) do
      begin
        InSim1.SetHeader(ISP_LAP, Laps[i], SizeOf(IS_LAP));
        Laps[i].PLID := i;
      end;
    send(Lfs, Laps, 3 * SizeOf(IS_LAP) + Piece, 0);
    Pass(100);
    Check('several packets at once, in order', Events.Laps = '1 2 3 ', Events.Laps);
    send(Lfs, TLfsBuffer(Pointer(@Laps[4])^)[Piece], SizeOf(IS_LAP) - Piece, 0);
    Pass(100);
    Check('the last one completed', Events.Laps = '1 2 3 4 ', Events.Laps);

    // The same with a message loop inside the first one's event, more packets coming meanwhile
    Events.Laps := '';
    Events.OnLap := SendMeanwhile;
    send(Lfs, Laps, 3 * SizeOf(IS_LAP) + Piece, 0);
    Pass(300);
    Check('packets during an event: none lost, in order', Events.Laps = '1 2 3 4 5 6 7 8 ', Events.Laps);

    // OutGauge, over UDP
    Free := OpenSocket(SOCK_DGRAM, Port);
    closesocket(Free);
    OutGauge1.OnPacket := Events.Gauges;
    OutGauge1.LocalAddress := '127.0.0.1';
    OutGauge1.Port := Port;
    OutGauge1.Active := true;
    SendGauges(Port);
    Pass(100);
    Check('OutGauge receives', Events.Gear = 4, IntToStr(Events.Gear));

    // LFS closes
    closesocket(Lfs);
    Pass(200);
    Check('told of the end of the connection', (Events.Disconnects = 1) and not InSim1.Active,
      IntToStr(Events.Disconnects));

    // Looked for in a thread: the connection made there is the one used
    InSim1.Reach(Events.Reached);
    Pass(300);
    Check('told that it is there again', Events.Found = 'yes ', Events.Found);
    InSim1.Active := true;
    Lfs := accept(Listener, nil, nil);
    Count := recv(Lfs, Buffer, SizeOf(IS_ISI), 0);
    Check('connected by it', InSim1.Active and (Count = SizeOf(IS_ISI)) and (Buffer[1] = ISP_ISI), IntToStr(Count));
    // LFS has time for objects before the connection ends, in any case the end is behind them
    InSim1.Send(ISP_VER, Ver, SizeOf(Ver)); // whatever came before
    recv(Lfs, Buffer, SizeOf(Buffer), 0);
    FillChar(Cone, SizeOf(Cone), 0);
    InSim1.SendObjects(PMO_DEL_OBJECTS, [Cone]);
    Start := GetTickCount;
    InSim1.Active := false;
    Start := GetTickCount - Start;
    Check('objects are waited for', (Start >= 150) and (Start < 600), IntToStr(Start));
    Count := recv(Lfs, Buffer, SizeOf(Buffer), 0);
    Check('... and sent before the end', (Buffer[1] = ISP_AXM) and (Count = 16 + SizeOf(IS_TINY)) and
      (Buffer[17] = ISP_TINY) and (Buffer[19] = TINY_CLOSE), IntToStr(Count));
    closesocket(Lfs);
    InSim1.Active := true;
    Lfs := accept(Listener, nil, nil);
    Start := GetTickCount;
    InSim1.Active := false;
    Check('without any it ends at once', GetTickCount - Start < 100, IntToStr(GetTickCount - Start));
    closesocket(Lfs);

    // Then there is none
    closesocket(Listener);
    InSim1.Reach(Events.Reached);
    Pass(3000);
    Check('told that there is none, no error', Events.Found = 'yes no ', Events.Found);
    Check('no error so far', Events.Errors = 0, IntToStr(Events.Errors));
    InSim1.Active := true;
    Check('no LFS: an error, not connected', (Events.Errors = 1) and not InSim1.Active, IntToStr(Events.Errors));
  finally
    OutGauge1.Free;
    InSim1.Free;
    Events.Free;
  end;
  Writeln(Failures, ' failed');
  ExitCode := Failures;
end.
