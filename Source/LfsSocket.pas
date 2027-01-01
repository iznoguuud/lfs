{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsSocket;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Messages, Classes, Sysutils, WinSock, LfsTypes, LfsConfig, LfsQueue;

type
  TLfsSocketErrorEvent = procedure(Sender: TObject; const ErrorMessage: string) of object;

  TLfsSocket = class;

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

  // A connection of a TLfsGame: TCP for InSim, UDP for OutGauge and OutSim
  TLfsSocket = class
  private
    FOwner: TObject;
    FKind: TLfsInputKind;
    FOnPacket: TLfsQueueEvent;
    FOnError: TLfsQueueTextEvent;
    FSocket: TSocket;
    FSocketAddr: TSockAddr;
    FAddress: string; // of the last Open
    FPort: Integer;
    FThread: TLfsSocketThread;
    FQueue: TLfsPacketQueue; // filled by the receive thread
    FWindow: HWND; // of Reach
    FReached: TSocket; // connected already, for the next Open (Reach)
    FReachNumber: Integer; // of the last Reach: one given up is another
    FOnReached: TLfsReachedEvent;
    function WSACheck(FunctionResult: integer): integer;
    procedure PacketCame(Kind: TLfsInputKind; const Packet; Size: Integer);
    procedure Fail(const Text: string);
    procedure WndProc(var Message: TMessage);
  public
    // OnPacket: what comes, with -1 for Size when the other side ended the connection or it failed. OnDone: after the
    // packets that arrived together. Owner: the Sender of what Reach tells
    constructor Create(Owner: TObject; Kind: TLfsInputKind; OnPacket: TLfsQueueEvent; OnDone: TThreadMethod;
      OnError: TLfsQueueTextEvent);
    destructor Destroy; override;
    // The connection made. TCP: to Address ('': this computer), the computer LFS runs on, and
    // Port. UDP: that of this computer's interface Address it receives on
    function Open(const Address: string; Port: Integer): boolean;
    // Ends the receive thread and drops what the connection left behind
    procedure Close;
    function IsOpen: boolean;
    function Send(var Packet; PacketLen: integer): integer;
    // TCP: looks, without waiting, whether Address and Port take a connection, and tells Told. The one it made is used
    // when it is opened next; GiveUpReach: neither
    procedure Reach(const Address: string; Port: Integer; Told: TLfsReachedEvent);
    procedure GiveUpReach;
    // Of the last Open
    property Port: Integer read FPort;
    // What it received and the main thread has not taken yet
    property Queue: TLfsPacketQueue read FQueue;
  end;

// The address (dotted or a host name) is this computer: '', 127.x.x.x, 0.0.0.0 or one of its own
// addresses
function LfsIsLocalAddress(const Address: string): boolean;

implementation

const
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
  FOwner.FQueue.Add(FOwner.FKind, FBuffer, Len);
  // No later data will post for the end of the connection: it must get through
  if Len < 0 then
    while not Terminated and not FOwner.FQueue.Post do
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

{ TLfsSocket }

constructor TLfsSocket.Create(Owner: TObject; Kind: TLfsInputKind; OnPacket: TLfsQueueEvent; OnDone: TThreadMethod;
  OnError: TLfsQueueTextEvent);
begin
  inherited Create;
  FOwner := Owner;
  FKind := Kind;
  FOnPacket := OnPacket;
  FOnError := OnError;
  FQueue := TLfsPacketQueue.Create(Kind = ikInSim, PacketCame, OnDone, Fail);
  FSocket := INVALID_SOCKET;
  FReached := INVALID_SOCKET;
end;

destructor TLfsSocket.Destroy;
begin
  Close;
  GiveUpReach;
  if FWindow <> 0 then
    Classes.DeallocateHWnd(FWindow);
  FQueue.Free;
  inherited;
end;

// Reports an unrecoverable stream error and drops the connection
procedure TLfsSocket.Fail(const Text: string);
begin
  FOnError(Text);
  FOnPacket(FKind, Text, -1);
end;

function TLfsSocket.WSACheck(FunctionResult: integer): integer;
var
  ErrorCode: integer;
begin
  if (FunctionResult = SOCKET_ERROR) or (FunctionResult = INVALID_SOCKET) then
    begin
      ErrorCode := WSAGetLastError;
      if not ((ErrorCode = WSAEWOULDBLOCK) or (ErrorCode = WSAEALREADY) or (ErrorCode = WSAEINVAL)) then
        FOnError(Format('[%s:%d] %s', [FAddress, FPort, WSAGetErrorMessage(ErrorCode)]));
    end;
  result := FunctionResult;
end;

procedure TLfsSocket.WndProc(var Message: TMessage);
begin
  if Message.Msg = WM_LFS_REACHED then
    begin
      if Message.LParam = FReachNumber then
        begin
          FReached := TSocket(Message.WParam);
          if Assigned(FOnReached) then FOnReached(FOwner, FReached <> INVALID_SOCKET);
        end
      else if TSocket(Message.WParam) <> INVALID_SOCKET then
        WinSock.closesocket(TSocket(Message.WParam));
    end
  else
    Message.Result := DefWindowProc(FWindow, Message.Msg, Message.WParam, Message.LParam);
end;

// Without an address it is this computer
function UsedAddress(const Address: string): string;
begin
  if Address = '' then Result := '127.0.0.1' else Result := Address;
end;

procedure TLfsSocket.Reach(const Address: string; Port: Integer; Told: TLfsReachedEvent);
begin
  GiveUpReach;
  if FWindow = 0 then FWindow := LfsNewWindow(WndProc);
  FOnReached := Told;
  TLfsReachThread.Create(FWindow, UsedAddress(Address), Port, FReachNumber);
end;

procedure TLfsSocket.GiveUpReach;
begin
  Inc(FReachNumber);
  if FReached <> INVALID_SOCKET then WinSock.closesocket(FReached);
  FReached := INVALID_SOCKET;
end;

function TLfsSocket.Open(const Address: string; Port: Integer): boolean;
var
  Value: integer;
begin
  FAddress := UsedAddress(Address);
  FPort := Port;
  FQueue.Open;
  if FKind = ikInSim then
    begin
      FSocket := FReached;
      FReached := INVALID_SOCKET;
      if FSocket = INVALID_SOCKET then FSocket := WSACheck(ConnectTcp(FAddress, FPort));
    end
  else
    begin
      FSocket := WSACheck(WinSock.socket(PF_INET, SOCK_DGRAM, IPPROTO_IP));
      if FSocket <> INVALID_SOCKET then
        begin
          Value := SOCKET_RECEIVE_BUFFER;
          WSACheck(setsockopt(FSocket, SOL_SOCKET, SO_RCVBUF, @Value, SizeOf(Value)));
          FSocketAddr := SocketAddress(FAddress, FPort);
          if WSACheck(bind(FSocket, FSocketAddr, SizeOf(FSocketAddr))) = SOCKET_ERROR then Close;
        end;
    end;
  Result := FSocket <> INVALID_SOCKET;
  if Result then
    FThread := TLfsSocketThread.Create(Self, FSocket);
end;

procedure TLfsSocket.Close;
var
  Thread: TLfsSocketThread;
begin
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
  FQueue.Clear;
end;

procedure TLfsSocket.PacketCame(Kind: TLfsInputKind; const Packet; Size: Integer);
begin
  if Size < 0 then Close;
  FOnPacket(Kind, Packet, Size);
end;

function TLfsSocket.IsOpen: boolean;
begin
  Result := FSocket <> INVALID_SOCKET;
end;

function TLfsSocket.Send(var Packet; PacketLen: integer): integer;
begin
  if Assigned(FQueue.Tap) then FQueue.Tap.Sent(Packet, PacketLen);
  if FSocket = INVALID_SOCKET then
    result := 0
  else if FKind = ikInSim then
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
