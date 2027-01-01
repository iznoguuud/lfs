{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsQueue;

{$INCLUDE .\LfsDefines.inc}

// TLfsPacketQueue: packets that wait for the main thread. A socket's receive thread puts them in (TLfsSocket), or a game that
// answers while the program is still in the call that asked (TLfsBaseGame): given at once they would come in the middle of
// that call. The program's message loop takes them out, or Flush.

interface

uses
  Windows, Messages, Classes, SysUtils, Math, SyncObjs, LfsTypes, LfsConfig;

type
  // Data waiting for the main thread: records of a TLfsChunk and its Len bytes. Clear keeps the memory for reuse
  TLfsChunk = packed record
    Len: Integer; // -1: the end of the connection
    Kind: TLfsInputKind;
  end;

  TLfsChunks = class
  private
    FData: TLfsByteArray;
    FCount: Integer;
  public
    procedure Add(Kind: TLfsInputKind; const Data; Len: Integer);
    procedure Clear;
    property Count: Integer read FCount;
  end;

  // Follows a queue (Tap), on the main thread: every packet, as it was before anything is done with it; -1 for Len: the
  // connection ended. Opts: OutSim's (OSO_x). And every packet the program sends
  TLfsTap = class
  public
    procedure Taken(Kind: TLfsInputKind; Opts: Word; const Packet; Len: Integer); virtual; abstract;
    procedure Sent(const Packet; Len: Integer); virtual; abstract;
  end;

  // Size in bytes, -1: the end of the connection
  TLfsQueueEvent = procedure(Kind: TLfsInputKind; const Packet; Size: Integer) of object;
  TLfsQueueTextEvent = procedure(const Text: string) of object;

  TLfsPacketQueue = class
  private
    FStream: boolean;
    FSizeFactor: Integer;
    FOnPacket: TLfsQueueEvent;
    FOnDone: TThreadMethod;
    FOnInvalid: TLfsQueueTextEvent;
    FTap: TLfsTap;
    FOpts: Word;
    FLock: TCriticalSection;
    FWaiting: TLfsChunks; // filled by any thread
    // Being processed by the main thread. An event may run a message loop (a script paused in the debugger, a dialog)
    // and with it a processing inside this one: that one goes on from here, so the packets stay in order.
    FReading: TLfsChunks;
    FReadAt: Integer; // of FReading, up to where it was read
    FChunkLeft: Integer; // bytes of its current chunk not read yet
    FWindow: HWND; // receives WM_LFS_QUEUE in the main thread
    FPosted: boolean; // a WM_LFS_QUEUE is on its way (under FLock)
    FConnection: Integer; // changes when it is cleared
    FPending: array[0..1023] of Byte; // the packet of a stream being put together (at most 255 * 4 bytes)
    FPendingLen: Integer;
    procedure WndProc(var Message: TMessage);
    procedure Process;
    procedure TakeWaiting;
    procedure SetReading(At: Integer = 0);
    function Next(out Kind: TLfsInputKind; var Packet: TLfsBuffer): Integer;
  public
    // Stream: what comes are pieces of a stream (TCP) of packets whose first byte is the size, in units of SizeFactor
    // bytes; else a packet each. OnDone: after the packets that arrived together. OnInvalid: no packet of a stream
    constructor Create(Stream: boolean; OnPacket: TLfsQueueEvent; OnDone: TThreadMethod; OnInvalid: TLfsQueueTextEvent = nil);
    destructor Destroy; override;
    // Before anything is put in, on the main thread: the program's message loop dispatches the messages of its window, a
    // console program's too (one without a loop gets no packets)
    procedure Open;
    // From any thread
    procedure Add(Kind: TLfsInputKind; const Data; Len: Integer);
    // Whether the main thread is told (it is unless its message queue is full: call it again)
    function Post: boolean;
    // What is in it processed at once, and what that brings
    procedure Flush;
    procedure Clear;
    property SizeFactor: Integer read FSizeFactor write FSizeFactor;
    // OutSim's Opts of the packets that come, for Tap
    property Opts: Word read FOpts write FOpts;
    // nil for none; it stays its maker's
    property Tap: TLfsTap read FTap write FTap;
  end;

implementation

const
  WM_LFS_QUEUE = WM_APP + $4C53;

{ TLfsChunks }

procedure TLfsChunks.Add(Kind: TLfsInputKind; const Data; Len: Integer);
var
  Chunk: TLfsChunk;
begin
  LfsReserve(FData, FCount + SizeOf(Chunk) + Max(Len, 0), 4096);
  Chunk.Len := Len;
  Chunk.Kind := Kind;
  Move(Chunk, FData[FCount], SizeOf(Chunk));
  Inc(FCount, SizeOf(Chunk));
  if Len > 0 then
    begin
      Move(Data, FData[FCount], Len);
      Inc(FCount, Len);
    end;
end;

procedure TLfsChunks.Clear;
begin
  FCount := 0;
end;

{ TLfsPacketQueue }

constructor TLfsPacketQueue.Create(Stream: boolean; OnPacket: TLfsQueueEvent; OnDone: TThreadMethod;
  OnInvalid: TLfsQueueTextEvent);
begin
  inherited Create;
  FStream := Stream;
  FOnPacket := OnPacket;
  FOnDone := OnDone;
  FOnInvalid := OnInvalid;
  FSizeFactor := 4;
  FLock := TCriticalSection.Create;
  FWaiting := TLfsChunks.Create;
  FReading := TLfsChunks.Create;
end;

destructor TLfsPacketQueue.Destroy;
begin
  if FWindow <> 0 then Classes.DeallocateHWnd(FWindow);
  FWaiting.Free;
  FReading.Free;
  FLock.Free;
  inherited;
end;

procedure TLfsPacketQueue.Open;
begin
  if FWindow = 0 then FWindow := LfsNewWindow(WndProc);
end;

procedure TLfsPacketQueue.WndProc(var Message: TMessage);
begin
  if Message.Msg = WM_LFS_QUEUE then
    Process
  else
    Message.Result := DefWindowProc(FWindow, Message.Msg, Message.WParam, Message.LParam);
end;

procedure TLfsPacketQueue.Add(Kind: TLfsInputKind; const Data; Len: Integer);
begin
  FLock.Acquire;
  try
    FWaiting.Add(Kind, Data, Len);
  finally
    FLock.Release;
  end;
  Post;
end;

// One message for all that waits
function TLfsPacketQueue.Post: boolean;
begin
  FLock.Acquire;
  try
    if not FPosted then FPosted := PostMessage(FWindow, WM_LFS_QUEUE, 0, 0);
    Result := FPosted;
  finally
    FLock.Release;
  end;
end;

procedure TLfsPacketQueue.Flush;
begin
  while FWaiting.Count > 0 do
    Process;
end;

procedure TLfsPacketQueue.Clear;
begin
  Inc(FConnection);
  FLock.Acquire;
  try
    FWaiting.Clear;
  finally
    FLock.Release;
  end;
  FReading.Clear;
  SetReading;
  FPendingLen := 0;
end;

// Everything put in since the last call, in one pass; inside another processing what is left of that one first. Each
// packet is handed on as a copy: what happens in its event does not reach it.
procedure TLfsPacketQueue.Process;
var
  Packet: TLfsBuffer;
  Kind: TLfsInputKind;
  Size, Connection: Integer;
  Taken: boolean;

begin
  // Data from now on needs a new message, however this ends (an exception in an event, a disconnect)
  FLock.Acquire;
  try
    FPosted := false;
  finally
    FLock.Release;
  end;
  Connection := FConnection;
  Taken := false;
  repeat
    Size := Next(Kind, Packet);
    if Size <> 0 then
      begin
        if Assigned(FTap) then FTap.Taken(Kind, FOpts, Packet, Size);
        FOnPacket(Kind, Packet, Size);
      end
    else if Taken then
      break
    else
      begin
        TakeWaiting;
        Taken := true;
      end;
  until Connection <> FConnection;
  if Assigned(FOnDone) then FOnDone;
end;

// What was put in since the last time becomes what is read
procedure TLfsPacketQueue.TakeWaiting;
var
  Swap: TLfsChunks;
begin
  SetReading;
  FReading.Clear;
  FLock.Acquire;
  try
    Swap := FWaiting;
    FWaiting := FReading;
    FReading := Swap;
  finally
    FLock.Release;
  end;
end;

procedure TLfsPacketQueue.SetReading(At: Integer);
begin
  FReadAt := At;
  FChunkLeft := 0;
end;

// The next complete packet of FReading; its size, 0 when there is none (one of a stream that has begun waits in
// FPending), -1 at the end of the connection
function TLfsPacketQueue.Next(out Kind: TLfsInputKind; var Packet: TLfsBuffer): Integer;
var
  Chunk: TLfsChunk;
  Size, Part: Integer;
begin
  Result := 0;
  Kind := ikInSim;
  repeat
    if FChunkLeft = 0 then
      begin
        if FReadAt >= FReading.Count then exit;
        Move(FReading.FData[FReadAt], Chunk, SizeOf(Chunk));
        SetReading(FReadAt + SizeOf(Chunk));
        Kind := Chunk.Kind;
        if Chunk.Len < 0 then
          begin
            Result := -1;
            exit;
          end;
        if not FStream then
          begin
            Move(FReading.FData[FReadAt], Packet, Chunk.Len);
            SetReading(FReadAt + Chunk.Len);
            Result := Chunk.Len;
            exit;
          end;
        FChunkLeft := Chunk.Len;
      end;
    if FPendingLen = 0 then FPending[0] := FReading.FData[FReadAt];
    Size := FPending[0] * FSizeFactor;
    if Size < 4 then
      begin
        FPendingLen := 0;
        FOnInvalid(Format('FATAL: Invalid packet size %d!', [Size]));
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

end.
