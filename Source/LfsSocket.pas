unit LfsSocket;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Messages, Classes, Sysutils, WinSock, Math, SyncObjs, Contnrs, InSim, LfsTypes, LfsConfig;

type
  TLfsSocketErrorEvent = procedure(Sender: TObject; const ErrorMessage: string) of object;

  TLfsSocketProtocol = (spTcp, spUdp);

  TLfsSocket = class;

  // Received data waiting for the main thread: records of Len (Integer) and Len bytes;
  // Len = -1 marks the end of the connection. Clear keeps the memory for reuse.
  TLfsSocketChunks = class
  private
    FData: TLfsByteArray;
    FCount: Integer;
  public
    procedure Add(const Data; Len: Integer);
    procedure Clear;
    property Count: Integer read FCount;
  end;

  // Receives on one socket and hands the data to the owner without waiting for it.
  // The owner stops it with Terminate, closes the socket (which ends recv) and waits
  // for it; a terminated thread never reports the end of the connection.
  TLfsSocketThread = class(TThread)
  private
    FOwner: TLfsSocket;
    FSocket: TSocket;
    FBuffer: TLfsBuffer;
    procedure Deliver(Len: Integer);
  protected
    procedure Execute; override;
  public
    constructor Create(AOwner: TLfsSocket; ASocket: TSocket);
  end;

  // Told by Reach: whether there is something that takes the connection
  TLfsReachedEvent = procedure(Sender: TObject; Reached: boolean) of object;

  // Connects (TCP) without holding up the program, which a computer that does not answer does for some 20 s, and gives
  // the socket to the window of a TLfsSocket. It frees itself
  TLfsReachThread = class(TThread)
  private
    FWindow: HWND;
    FAddress: string;
    FPort, FNumber: Integer;
  protected
    procedure Execute; override;
  public
    constructor Create(Window: HWND; const Address: string; Port, Number: Integer);
  end;

  // What a TLfsSocket is connected to in place of a socket while it is its Peer: LFS played inside the program
  // (TLfsEmulator). What the peer gives goes the way of received data: queued, put together, processed in batches.
  TLfsPeer = class(TComponent)
  protected
    // Socket has sent Len bytes of Data
    procedure Received(Socket: TLfsSocket; const Data; Len: Integer); virtual; abstract;
    // Len bytes of Data for Socket, which its message loop processes (or Flush); -1: the connection ends
    procedure Deliver(Socket: TLfsSocket; const Data; Len: Integer);
    // Processes what was delivered to Socket at once, and what that brings
    procedure Flush(Socket: TLfsSocket);
  public
    // Every track is the built-in circuit (TLfsTrackPath.MakeCircuit), whatever its name
    function BuiltInCircuit: boolean; virtual;
  end;

  TLfsSocket = class(TComponent)
  private
    FPeer: TLfsPeer;
    FPeerOpen: boolean; // connected to FPeer
    FThread: TLfsSocketThread;
    FLock: TCriticalSection;
    FQueueLock: TCriticalSection;
    FQueue: TLfsSocketChunks; // filled by the receive thread
    // Being processed by the main thread. An event may run a message loop (a script paused in the debugger, a dialog)
    // and with it a processing inside this one: that one goes on from here, so the packets stay in order.
    FReading: TLfsSocketChunks;
    FReadAt: Integer; // of FReading, up to where it was read
    FChunkLeft: Integer; // bytes of its current chunk not read yet
    FWindow: HWND; // receives WM_LFS_SOCKET in the main thread
    FPosted: boolean; // a WM_LFS_SOCKET is on its way (under FQueueLock)
    FConnection: Integer; // changes when the socket closes
    FPending: array[0..1023] of Byte; // the TCP packet being put together (at most 255 * 4 bytes)
    FPendingLen: Integer;
    FOnError: TLfsSocketErrorEvent;
    FStreamedActive: boolean; // Active read from the form file, not applied yet (Loaded)
    FReached: TSocket; // connected already, for the next activation (Reach)
    FReachNumber: Integer; // of the last Reach: one given up is another
    FOnReached: TLfsReachedEvent;
    procedure SetPeer(const Value: TLfsPeer);
    function WSACheck(FunctionResult: integer): integer;
    procedure NeedWindow;
    procedure SetVersion(const Value: byte);
    procedure SocketClosed;
    procedure Fail(const Text: string);
    procedure Enqueue(const Data; Len: Integer);
    function Post: boolean;
    procedure ProcessQueue;
    procedure WndProc(var Message: TMessage);
    procedure TakeQueue;
    procedure SetReading(At: Integer = 0);
    function NextPacket(var Packet: TLfsBuffer): Integer;
  protected
    FProtocol: TLfsSocketProtocol;
    FSocket: TSocket;
    FSocketAddr: TSockAddr;
    FSizeFactor: byte;
    FActive: boolean;
    FAddress: string;
    FPort: Integer;
    FVersion: byte;
    FPacketSize: Integer; // size in bytes of the packet passed to ProcessPacket
    procedure ProcessPacket(const packet); virtual; abstract;
    // After the packets of one batch (all that arrived together): the place for work that
    // is needed once for all of them
    procedure BatchDone; virtual;
    procedure Activate; virtual; abstract;
    // When FromLfs: the connection settings of the running LFS, before activating; Config.Folder
    // is '' when LFS is not running. The properties keep what Config does not give. False:
    // it cannot activate (the reason reported with Error).
    function ApplyLfsConfig(const Config: TLfsConfig): boolean; virtual;
    // The settings file a component names, read before activating (and before the running LFS is asked): its values
    // replace the properties it names
    procedure ReadConfigFile; virtual;
    procedure Loaded; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Deactivate; virtual; abstract;
    // The connection made: with Peer, or a socket's (Listen: a UDP socket bound to Address and Port)
    function OpenConnection(Listen: boolean): boolean;
    procedure CloseSocket;
    procedure SetActive(const Value: boolean);
    function UseLfsConfig: boolean;
    function UsedAddress: string;
    function Send(var Packet; PacketLen: integer): integer;
    procedure Error(Text: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    property Active: boolean read FActive write SetActive;
    // It takes its connection from the LFS running on this computer as it activates (LfsConfig)
    function FromLfs: boolean; virtual;
    // TCP: looks, without waiting, whether Address and Port take a connection, and tells Told. The one it made is used
    // when the component is activated next; GiveUpReach: neither
    procedure Reach(Told: TLfsReachedEvent);
    procedure GiveUpReach;
    // The bytes of an InSim packet, as its first byte tells
    function PacketLength(const Packet): Integer;
    // Activated, it connects to Peer instead of LFS: no socket, and neither the
    // settings file (ReadConfigFile) nor the running LFS is looked at. Changing it disconnects.
    property Peer: TLfsPeer read FPeer write SetPeer;
    // TCP (InSim): where it connects, the computer LFS runs on. UDP (OutSim, OutGauge): the
    // interface of this computer it receives on. Published by each component under its own name
    // (TLfsInSim.Address, TLfsOut.LocalAddress).
    property Address: string read FAddress write FAddress;
    // InSim version asked for in IS_ISI; LFS sends some packets only to the current one. Sizes
    // the packets of the TCP stream; UDP does not use it (published by TLfsInSim only).
    property Version: byte read FVersion write SetVersion default INSIM_VERSION;
  published
    property Port: Integer read FPort write FPort;
    property OnError: TLfsSocketErrorEvent read FOnError write FOnError;
  end;

// The address (dotted or a host name) is this computer: '', 127.x.x.x, 0.0.0.0 or one of its own
// addresses
function LfsIsLocalAddress(const Address: string): boolean;

implementation

const
  WM_LFS_SOCKET = WM_APP + $4C53;
  WM_LFS_ACTIVATE = WM_APP + $4C54; // Active from the form file, posted by Loaded
  WM_LFS_REACHED = WM_APP + $4C55; // from a TLfsReachThread: its socket and number
  SOCKET_RECEIVE_BUFFER = 256 * 1024; // kernel buffer: survives a busy main thread

function WSAGetErrorMessage(ErrorCode: Integer): string;
var
  Buffer: array[0..255] of Char;
begin
  FormatMessage(FORMAT_MESSAGE_FROM_SYSTEM or FORMAT_MESSAGE_IGNORE_INSERTS, nil, ErrorCode, 0, Buffer, Length(Buffer), nil);
  result := Trim(StrPas(Buffer));
end;

// Dotted address or host name to an IPv4 address in network byte order
function ResolveAddress(const Address: string): u_long;
var
  Host: PHostEnt;
begin
  Result := inet_addr(PAnsiChar(AnsiString(Address)));
  if Result = u_long(INADDR_NONE) then
    begin
      Host := gethostbyname(PAnsiChar(AnsiString(Address)));
      if Host <> nil then
        Result := PInAddr(Host^.h_addr_list^)^.S_addr;
    end;
end;

// An IPv4 address in network byte order (the first byte the lowest) is 127.x.x.x
function IsLoopback(Value: u_long): boolean;
begin
  Result := (Value <> u_long(INADDR_NONE)) and ((Value and $FF) = 127);
end;

function LfsIsLocalAddress(const Address: string): boolean;
var
  Value: u_long;
  Name: array[0..255] of AnsiChar;
  Host: PHostEnt;
  Entry: ^PInAddr;
begin
  Result := Address = '';
  if Result then exit;
  Value := ResolveAddress(Address);
  Result := (Value = INADDR_ANY) or IsLoopback(Value);
  if Result or (Value = u_long(INADDR_NONE)) then exit;
  if gethostname(Name, SizeOf(Name)) <> 0 then exit;
  Host := gethostbyname(Name);
  if Host = nil then exit;
  Entry := Pointer(Host^.h_addr_list);
  while Entry^ <> nil do
    begin
      if Entry^^.S_addr = Value then
        begin
          Result := true;
          exit;
        end;
      Inc(Entry);
    end;
end;

{ TLfsSocketChunks }

procedure TLfsSocketChunks.Add(const Data; Len: Integer);
var
  Needed: Integer;
begin
  Needed := FCount + SizeOf(Len) + Max(Len, 0);
  LfsReserve(FData, Needed, 4096);
  Move(Len, FData[FCount], SizeOf(Len));
  Inc(FCount, SizeOf(Len));
  if Len > 0 then
    begin
      Move(Data, FData[FCount], Len);
      Inc(FCount, Len);
    end;
end;

procedure TLfsSocketChunks.Clear;
begin
  FCount := 0;
end;

{ TLfsSocketThread }

constructor TLfsSocketThread.Create(AOwner: TLfsSocket; ASocket: TSocket);
begin
  FOwner := AOwner;
  FSocket := ASocket;
  inherited Create(false);
end;

procedure TLfsSocketThread.Execute;
var
  Len: Integer;
begin
  while not Terminated do
    begin
      Len := recv(FSocket, FBuffer, SizeOf(FBuffer), 0);
      if Len <= 0 then break; // connection closed
      Deliver(Len);
    end;
  if not Terminated then
    Deliver(-1);
end;

// Queued for the main thread, which gets one message per batch: the events never run on this thread (a console
// program dispatches its main thread's messages too)
procedure TLfsSocketThread.Deliver(Len: Integer);
begin
  FOwner.Enqueue(FBuffer, Len);
  // No later data will post for the end of the connection: it must get through
  if Len < 0 then
    while not Terminated and not FOwner.Post do
      Sleep(50);
end;

function SocketAddress(const Address: string; Port: Integer): TSockAddr;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.sin_family := AF_INET;
  Result.sin_port := htons(Port);
  Result.sin_addr.S_addr := ResolveAddress(Address);
end;

// A TCP socket connected to Address and Port, INVALID_SOCKET without an answer (WSAGetLastError tells why)
function ConnectTcp(const Address: string; Port: Integer): TSocket;
var
  Addr: TSockAddr;
  Value, Error: Integer;
begin
  Result := WinSock.socket(PF_INET, SOCK_STREAM, IPPROTO_IP);
  if Result = INVALID_SOCKET then exit;
  Value := SOCKET_RECEIVE_BUFFER;
  setsockopt(Result, SOL_SOCKET, SO_RCVBUF, @Value, SizeOf(Value));
  Value := 1; // small packets (replies, buttons) go out at once, no Nagle delay
  setsockopt(Result, IPPROTO_TCP, TCP_NODELAY, @Value, SizeOf(Value));
  Addr := SocketAddress(Address, Port);
  if connect(Result, Addr, SizeOf(Addr)) <> SOCKET_ERROR then exit;
  Error := WSAGetLastError;
  closesocket(Result);
  WSASetLastError(Error);
  Result := INVALID_SOCKET;
end;

{ TLfsReachThread }

constructor TLfsReachThread.Create(Window: HWND; const Address: string; Port, Number: Integer);
begin
  FWindow := Window;
  FAddress := Address;
  UniqueString(FAddress);
  FPort := Port;
  FNumber := Number;
  FreeOnTerminate := true;
  inherited Create(false);
end;

procedure TLfsReachThread.Execute;
var
  Socket: TSocket;
begin
  Socket := ConnectTcp(FAddress, FPort);
  // The component is gone
  if not PostMessage(FWindow, WM_LFS_REACHED, WPARAM(Socket), FNumber) and (Socket <> INVALID_SOCKET) then
    closesocket(Socket);
end;

{ TLfsPeer }

procedure TLfsPeer.Deliver(Socket: TLfsSocket; const Data; Len: Integer);
begin
  if Socket.FPeerOpen then Socket.Enqueue(Data, Len);
end;

function TLfsPeer.BuiltInCircuit: boolean;
begin
  Result := false;
end;

procedure TLfsPeer.Flush(Socket: TLfsSocket);
begin
  while Socket.FQueue.Count > 0 do
    Socket.ProcessQueue;
end;

{ TLfsSocket }

constructor TLfsSocket.Create(AOwner: TComponent);
begin
  inherited;
  FLock := TCriticalSection.Create;
  FQueueLock := TCriticalSection.Create;
  FQueue := TLfsSocketChunks.Create;
  FReading := TLfsSocketChunks.Create;
  Version := INSIM_VERSION;
  FActive := false;
  FPort := 0;
  FSocket := INVALID_SOCKET;
  FReached := INVALID_SOCKET;
  FProtocol := spTcp;
end;

destructor TLfsSocket.Destroy;
begin
  Active := false;
  CloseSocket;
  GiveUpReach;
  if FWindow <> 0 then
    Classes.DeallocateHWnd(FWindow);
  FLock.Free;
  FQueueLock.Free;
  FQueue.Free;
  FReading.Free;
  inherited;
end;

procedure TLfsSocket.Error(Text: string);
begin
  if Assigned(FOnError) then FOnError(self, Text);
end;

// Reports an unrecoverable stream error and drops the connection
procedure TLfsSocket.Fail(const Text: string);
begin
  Error(Text);
  FPendingLen := 0;
  Active := false;
end;

function TLfsSocket.WSACheck(FunctionResult: integer): integer;
var
  ErrorCode: integer;
begin
  if (FunctionResult = SOCKET_ERROR) or (FunctionResult = INVALID_SOCKET) then
    begin
      ErrorCode := WSAGetLastError;
      if not ((ErrorCode = WSAEWOULDBLOCK) or (ErrorCode = WSAEALREADY) or (ErrorCode = WSAEINVAL)) then
        Error(Format('[%s:%d] %s', [UsedAddress, FPort, WSAGetErrorMessage(ErrorCode)]));
    end;
  result := FunctionResult;
end;

// Receive thread: queues the data for the main thread and tells it, once per batch
procedure TLfsSocket.Enqueue(const Data; Len: Integer);
begin
  FQueueLock.Acquire;
  try
    FQueue.Add(Data, Len);
  finally
    FQueueLock.Release;
  end;
  Post;
end;

// Whether a WM_LFS_SOCKET is on its way (one is posted unless it is). PostMessage fails
// when the thread's message queue is full: the next call tries again.
function TLfsSocket.Post: boolean;
begin
  FQueueLock.Acquire;
  try
    if not FPosted then
      FPosted := PostMessage(FWindow, WM_LFS_SOCKET, 0, 0);
    Result := FPosted;
  finally
    FQueueLock.Release;
  end;
end;

// Main thread: everything received since the last call, in one pass; inside another processing what is left of that
// one first. Each packet is handed on as a copy: what happens in its event does not reach it.
procedure TLfsSocket.ProcessQueue;
var
  Packet: TLfsBuffer;
  Size, Connection: Integer;
  Taken: boolean;
begin
  // Data from now on needs a new message, however this ends (an exception in an event, a disconnect)
  FQueueLock.Acquire;
  try
    FPosted := false;
  finally
    FQueueLock.Release;
  end;
  Connection := FConnection;
  Taken := false;
  repeat
    Size := NextPacket(Packet);
    if Size < 0 then
      SocketClosed
    else if Size > 0 then
      begin
        FPacketSize := Size;
        if (FProtocol = spUdp) or (Packet[1] in [1..ISP_SET]) then ProcessPacket(Packet);
      end
    else if Taken then
      break
    else
      begin
        TakeQueue;
        Taken := true;
      end;
  until Connection <> FConnection;
  BatchDone;
end;

// What was received since the last time becomes what is read
procedure TLfsSocket.TakeQueue;
var
  Swap: TLfsSocketChunks;
begin
  SetReading;
  FReading.Clear;
  FQueueLock.Acquire;
  try
    Swap := FQueue;
    FQueue := FReading;
    FReading := Swap;
  finally
    FQueueLock.Release;
  end;
end;

procedure TLfsSocket.SetReading(At: Integer);
begin
  FReadAt := At;
  FChunkLeft := 0;
end;

// The next complete packet of FReading; its size, 0 when there is none (a TCP packet begun waits in FPending), -1 at the
// end of the connection. UDP: one packet per datagram. TCP: a stream of packets whose first byte is the size.
function TLfsSocket.NextPacket(var Packet: TLfsBuffer): Integer;
var
  Size, Part: Integer;
begin
  Result := 0;
  repeat
    if FChunkLeft = 0 then
      begin
        if FReadAt >= FReading.Count then exit;
        Move(FReading.FData[FReadAt], Size, SizeOf(Size));
        SetReading(FReadAt + SizeOf(Size));
        if Size < 0 then
          begin
            Result := -1;
            exit;
          end;
        if FProtocol = spUdp then
          begin
            Move(FReading.FData[FReadAt], Packet, Size);
            SetReading(FReadAt + Size);
            Result := Size;
            exit;
          end;
        FChunkLeft := Size;
      end;
    if FPendingLen = 0 then FPending[0] := FReading.FData[FReadAt];
    Size := PacketLength(FPending);
    if Size < 4 then
      begin
        Fail(Format('FATAL: Invalid packet size %d!', [Size]));
        exit;
      end;
    Part := Min(Size - FPendingLen, FChunkLeft);
    Move(FReading.FData[FReadAt], FPending[FPendingLen], Part);
    Inc(FReadAt, Part);
    Dec(FChunkLeft, Part);
    Inc(FPendingLen, Part);
  until FPendingLen = Size;
  Move(FPending, Packet, Size);
  FPendingLen := 0;
  Result := Size;
end;

function TLfsSocket.PacketLength(const Packet): Integer;
begin
  Result := Byte(Packet) * FSizeFactor;
end;

procedure TLfsSocket.WndProc(var Message: TMessage);
begin
  if Message.Msg = WM_LFS_SOCKET then
    ProcessQueue
  else if Message.Msg = WM_LFS_REACHED then
    begin
      if Message.LParam = FReachNumber then
        begin
          FReached := TSocket(Message.WParam);
          if Assigned(FOnReached) then FOnReached(Self, FReached <> INVALID_SOCKET);
        end
      else if TSocket(Message.WParam) <> INVALID_SOCKET then
        WinSock.closesocket(TSocket(Message.WParam));
    end
  else if Message.Msg = WM_LFS_ACTIVATE then
    begin
      // Not when the program set Active since (SetActive cleared it)
      if FStreamedActive then SetActive(true);
    end
  else
    Message.Result := DefWindowProc(FWindow, Message.Msg, Message.WParam, Message.LParam);
end;

procedure TLfsSocket.BatchDone;
begin
end;

procedure TLfsSocket.Reach(Told: TLfsReachedEvent);
begin
  GiveUpReach;
  NeedWindow;
  FOnReached := Told;
  TLfsReachThread.Create(FWindow, UsedAddress, FPort, FReachNumber);
end;

procedure TLfsSocket.GiveUpReach;
begin
  Inc(FReachNumber);
  if FReached <> INVALID_SOCKET then WinSock.closesocket(FReached);
  FReached := INVALID_SOCKET;
end;

function TLfsSocket.OpenConnection(Listen: boolean): boolean;
var
  Value: integer;
begin
  FPendingLen := 0;
  NeedWindow;
  FPeerOpen := Assigned(FPeer);
  Result := FPeerOpen;
  if Result then exit;
  if FProtocol = spTcp then
    begin
      FSocket := FReached;
      FReached := INVALID_SOCKET;
      if FSocket = INVALID_SOCKET then FSocket := WSACheck(ConnectTcp(UsedAddress, FPort));
    end
  else
    begin
      FSocket := WSACheck(WinSock.socket(PF_INET, SOCK_DGRAM, IPPROTO_IP));
      if FSocket <> INVALID_SOCKET then
        begin
          Value := SOCKET_RECEIVE_BUFFER;
          WSACheck(setsockopt(FSocket, SOL_SOCKET, SO_RCVBUF, @Value, SizeOf(Value)));
          FSocketAddr := SocketAddress(UsedAddress, FPort);
          if Listen and (WSACheck(bind(FSocket, FSocketAddr, SizeOf(FSocketAddr))) = SOCKET_ERROR) then CloseSocket;
        end;
    end;
  Result := FSocket <> INVALID_SOCKET;
  if Result then
    FThread := TLfsSocketThread.Create(Self, FSocket);
end;

procedure TLfsSocket.SetPeer(const Value: TLfsPeer);
begin
  if Value = FPeer then exit;
  // Not while its form loads: the Active of the form file is applied after (Loaded)
  if FActive then Active := false;
  LfsRelink(Self, TComponent(FPeer), Value);
end;

procedure TLfsSocket.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FPeer) then
    begin
      Active := false;
      FPeer := nil;
    end;
end;

// Stops the receive thread, closes the socket and drops what the connection left behind
procedure TLfsSocket.CloseSocket;
var
  Thread: TLfsSocketThread;
begin
  Inc(FConnection);
  FPeerOpen := false;
  Thread := FThread;
  FThread := nil;
  if Assigned(Thread) then
    Thread.Terminate;
  if FSocket <> INVALID_SOCKET then
    begin
      shutdown(FSocket, SD_BOTH);
      WinSock.closesocket(FSocket); // ends a blocking recv
      FSocket := INVALID_SOCKET;
    end;
  if Assigned(Thread) then
    begin
      Thread.WaitFor;
      Thread.Free;
    end;
  FQueueLock.Acquire;
  try
    FQueue.Clear;
  finally
    FQueueLock.Release;
  end;
  FReading.Clear;
  SetReading;
  FPendingLen := 0;
end;

// The peer closed the connection or the socket failed
procedure TLfsSocket.SocketClosed;
begin
  CloseSocket;
  Active := false;
end;

procedure TLfsSocket.SetVersion(const Value: byte);
begin
  FVersion := Value;
  FSizeFactor := iif(FVersion > 8, 4, 1);
end;

function TLfsSocket.FromLfs: boolean;
begin
  Result := false;
end;

// Without an address it is this computer
function TLfsSocket.UsedAddress: string;
begin
  Result := FAddress;
  if Result = '' then Result := '127.0.0.1';
end;

function TLfsSocket.UseLfsConfig: boolean;
var
  Config: TLfsConfig;
begin
  LfsReadConfig(Config);
  Result := ApplyLfsConfig(Config);
end;

function TLfsSocket.ApplyLfsConfig(const Config: TLfsConfig): boolean;
begin
  Result := true;
end;

procedure TLfsSocket.ReadConfigFile;
begin
end;

// The window of WM_LFS_SOCKET and WM_LFS_ACTIVATE, made the first time, on the main thread: the program's message
// loop dispatches its messages, a console program's too (one without a loop gets no packets)
procedure TLfsSocket.NeedWindow;
begin
  if FWindow = 0 then FWindow := LfsNewWindow(WndProc);
end;

// Active from the form file, applied by the message loop, after the owner is created: the events of the connection
// then find what its OnCreate set up. At design time (or when the message cannot be posted) at once, all of the form
// read: every property and event is set, the linked components are.
procedure TLfsSocket.Loaded;
begin
  inherited;
  if not FStreamedActive then exit;
  if not (csDesigning in ComponentState) then
    begin
      NeedWindow;
      if PostMessage(FWindow, WM_LFS_ACTIVATE, 0, 0) then exit;
    end;
  SetActive(true);
end;

procedure TLfsSocket.SetActive(const Value: boolean);
begin
  if csLoading in ComponentState then
    begin
      FStreamedActive := Value;
      exit;
    end;
  // Set by the program: the Active of the form file is not applied any more
  FStreamedActive := false;
  if (FActive = Value) then exit;
  FLock.Acquire;
  try
    if (FActive <> Value) then
      begin
        FActive := Value;
        if FActive then
          begin
            // The file and the running LFS tell how to reach LFS: not asked with a peer in its place
            if (FPeer = nil) and not (csDesigning in ComponentState) then ReadConfigFile;
            if FromLfs and (FPeer = nil) and not (csDesigning in ComponentState) and not UseLfsConfig then
              begin
                FActive := false;
                exit;
              end;
            Activate;
          end
        else
          Deactivate;
      end;
  finally
    FLock.Release;
  end;
end;

function TLfsSocket.Send(var Packet; PacketLen: integer): integer;
begin
  if FPeerOpen then
    begin
      Result := PacketLen;
      FPeer.Received(Self, Packet, PacketLen);
    end
  else if FSocket = INVALID_SOCKET then
    result := 0
  else if FProtocol = spTcp then
    result := WSACheck(WinSock.send(FSocket, Packet, PacketLen, 0))
  else
    result := WSACheck(sendto(FSocket, Packet, PacketLen, 0, FSocketAddr, SizeOf(FSocketAddr)));
end;

var
  WSAData: TWSAData;
initialization
  WSAStartup($0101, WSAData);
finalization
  WSACleanup;
end.
