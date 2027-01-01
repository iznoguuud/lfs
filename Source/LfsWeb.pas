{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsWeb;

{$INCLUDE .\LfsDefines.inc}

// TLfsWeb: requests to addresses on the web (https alone), each on a thread of its own, their answers on the main thread
// (OnAnswer), whose message loop must run. It keeps nothing between two requests: no cookies, no passwords of Windows',
// and an answer that sends elsewhere (3xx) is given as it is, not followed.

interface

uses
  Windows, Messages, SysUtils, Classes, LfsTypes;

const
  LfsWebAnswerMax = 8 shl 20; // bytes of an answer
  LfsWebBodyMax = 1 shl 20; // ... of a request
  LfsWebWaitingMax = 100; // requests that wait for their turn
  LfsWebMethods: array[0..5] of string = ('GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'HEAD');

type
  // Status: HTTP's (200: fine), and Text the answer; 0: there was none, Text tells why
  TLfsWebAnswer = procedure(Sender: TObject; const Name: string; Status: Integer; const Text: WideString) of object;

  TLfsWeb = class
  private
    FWindow: HWND;
    FRunning, FWaiting: TList; // of TWebJob
    FOnAnswer: TLfsWebAnswer;
    FAnswerBytes: AnsiString;
    procedure StartNext;
    procedure WndProc(var Message: TMessage);
  public
    constructor Create;
    destructor Destroy; override;
    // Name: of the request, for its answer. Headers: lines 'Name: value' with CRLF between, '' for none. An exception
    // when too many wait already
    procedure Send(const Name: string; const Url, Method, Headers: WideString; const Body: TLfsUtf8);
    // What was asked for so far gets no answer any more, and what waits is not sent
    procedure Forget;
    property OnAnswer: TLfsWebAnswer read FOnAnswer write FOnAnswer;
    // In OnAnswer: the answer as it came, for a file
    property AnswerBytes: AnsiString read FAnswerBytes;
  end;

// The host of an https address in small letters, with its port when it is another than 443; '' for any other text
function LfsWebHost(const Url: WideString): string;

implementation

const
  WM_ANSWERED = WM_USER + 1; // LParam: the TWebJob
  AtOnce = 4; // requests on their way
  // ms
  ConnectTime = 10000;
  AnswerTime = 15000; // for the next piece of an answer
  WholeTime = 30000;

  // Of winhttp.h, which Delphi 7 has not
  ACCESS_DEFAULT_PROXY = 0;
  ACCESS_AUTOMATIC_PROXY = 4; // from Windows 8.1 on
  FLAG_SECURE = $00800000;
  OPTION_DISABLE_FEATURE = 63;
  DISABLE_COOKIES = 1;
  DISABLE_REDIRECTS = 2;
  DISABLE_AUTHENTICATION = 4;
  QUERY_STATUS_CODE = 19;
  QUERY_FLAG_NUMBER = $20000000;

type
  TWebJob = class
    Name: string;
    Host, Path, Method, Headers: WideString;
    Port: Word;
    Body: TLfsUtf8;
    Status: Integer;
    Answer: AnsiString;
    Problem: string;
    Window: HWND; // told when it is done; 0: nobody waits any more. Changed under Lock
    Told: boolean; // the message is on its way
    procedure Run;
  end;

var
  Lock: TRTLCriticalSection;
  Loaded: boolean;
  WinHttpOpen: function(Agent: PWideChar; Access: DWORD; Proxy, Bypass: PWideChar; Flags: DWORD): Pointer; stdcall;
  WinHttpSetTimeouts: function(Handle: Pointer; Resolve, Connect, Send, Receive: Integer): BOOL; stdcall;
  WinHttpConnect: function(Session: Pointer; Host: PWideChar; Port: Word; Reserved: DWORD): Pointer; stdcall;
  WinHttpOpenRequest: function(Connect: Pointer; Method, Path, Version, Referrer: PWideChar; Accept: Pointer;
    Flags: DWORD): Pointer; stdcall;
  WinHttpSetOption: function(Handle: Pointer; Option: DWORD; Buffer: Pointer; Size: DWORD): BOOL; stdcall;
  WinHttpSendRequest: function(Request: Pointer; Headers: PWideChar; HeadersLength: DWORD; Body: Pointer;
    BodyLength, Total: DWORD; Context: Pointer): BOOL; stdcall;
  WinHttpReceiveResponse: function(Request, Reserved: Pointer): BOOL; stdcall;
  WinHttpQueryHeaders: function(Request: Pointer; Info: DWORD; Name, Buffer: Pointer; var Size: DWORD;
    Index: Pointer): BOOL; stdcall;
  WinHttpReadData: function(Request, Buffer: Pointer; Size: DWORD; var Read: DWORD): BOOL; stdcall;
  WinHttpCloseHandle: function(Handle: Pointer): BOOL; stdcall;

// On the main thread, before the first request
procedure LoadWinHttp;

  function Find(const Name: string): Pointer;
  begin
    Result := LfsDllFunction('winhttp.dll', Name);
    if Result = nil then raise Exception.Create('This Windows has no WinHTTP: no requests to the web');
  end;

begin
  if Loaded then exit;
  @WinHttpOpen := Find('WinHttpOpen');
  @WinHttpSetTimeouts := Find('WinHttpSetTimeouts');
  @WinHttpConnect := Find('WinHttpConnect');
  @WinHttpOpenRequest := Find('WinHttpOpenRequest');
  @WinHttpSetOption := Find('WinHttpSetOption');
  @WinHttpSendRequest := Find('WinHttpSendRequest');
  @WinHttpReceiveResponse := Find('WinHttpReceiveResponse');
  @WinHttpQueryHeaders := Find('WinHttpQueryHeaders');
  @WinHttpReadData := Find('WinHttpReadData');
  @WinHttpCloseHandle := Find('WinHttpCloseHandle');
  Loaded := true;
end;

// The parts of an https address; false for any other text. What stands before an @ would be a name and a password, and
// make another host look like the one that is meant: no address here has one
function SplitUrl(const Url: WideString; out Host: string; out Port: Word; out Path: WideString): boolean;
const
  Scheme = 'https://';
var
  Rest: WideString;
  Number, i: Integer;
begin
  Result := false;
  Host := '';
  Port := 443;
  if not SameText(string(Copy(Url, 1, Length(Scheme))), Scheme) then exit;
  for i := 1 to Length(Url) do
    if (Url[i] <= ' ') or (Url[i] > '~') or (Url[i] = '\') then exit;
  Rest := Copy(Url, Length(Scheme) + 1, MaxInt);
  i := 1;
  while (i <= Length(Rest)) and (Rest[i] <> '/') and (Rest[i] <> '?') and (Rest[i] <> '#') do
    Inc(i);
  Host := LowerCase(string(Copy(Rest, 1, i - 1)));
  Path := Copy(Rest, i, MaxInt);
  i := Pos('#', Path);
  if i > 0 then Delete(Path, i, MaxInt);
  if (Path = '') or (Path[1] <> '/') then Path := '/' + Path;
  i := Pos(':', Host);
  if i > 0 then
    begin
      Number := StrToIntDef(Copy(Host, i + 1, MaxInt), 0);
      if (Number < 1) or (Number > 65535) then exit;
      Port := Number;
      Delete(Host, i, MaxInt);
    end;
  if Host = '' then exit;
  for i := 1 to Length(Host) do
    if not LfsCharIn(Host[i], ['a'..'z', '0'..'9', '.', '-']) then exit;
  Result := true;
end;

function LfsWebHost(const Url: WideString): string;
var
  Port: Word;
  Path: WideString;
begin
  if not SplitUrl(Url, Result, Port, Path) then
    Result := ''
  else if Port <> 443 then
    Result := Format('%s:%d', [Result, Port]);
end;

{ TWebJob }

function ProblemText(Code: DWORD): string;
begin
  case Code of
    12002: Result := 'no answer in time';
    12007: Result := 'there is no such address';
    12029: Result := 'it cannot be reached';
    12030: Result := 'the connection was lost';
    12175: Result := 'its certificate is not trusted';
  else
    Result := Format('Windows'' error %d', [Code]);
  end;
end;

// On its thread
procedure TWebJob.Run;
var
  Session, Connection, Request: Pointer;
  Features, Size, Read, Code, Start: DWORD;
  Buffer: array[0..8191] of AnsiChar;
  Piece: AnsiString;

  procedure Check(Ok: boolean);
  begin
    if not Ok then raise Exception.Create(ProblemText(GetLastError));
  end;

begin
  Connection := nil;
  Request := nil;
  Start := GetTickCount;
  Session := WinHttpOpen('LfsUI', ACCESS_AUTOMATIC_PROXY, nil, nil, 0);
  if Session = nil then Session := WinHttpOpen('LfsUI', ACCESS_DEFAULT_PROXY, nil, nil, 0);
  try
    Check(Session <> nil);
    WinHttpSetTimeouts(Session, ConnectTime, ConnectTime, AnswerTime, AnswerTime);
    Connection := WinHttpConnect(Session, PWideChar(Host), Port, 0);
    Check(Connection <> nil);
    Request := WinHttpOpenRequest(Connection, PWideChar(Method), PWideChar(Path), nil, nil, nil, FLAG_SECURE);
    Check(Request <> nil);
    Features := DISABLE_COOKIES or DISABLE_REDIRECTS or DISABLE_AUTHENTICATION;
    Check(WinHttpSetOption(Request, OPTION_DISABLE_FEATURE, @Features, SizeOf(Features)));
    Check(WinHttpSendRequest(Request, PWideChar(Headers), Length(Headers), PAnsiChar(Body), Length(Body), Length(Body),
      nil));
    Check(WinHttpReceiveResponse(Request, nil));
    Size := SizeOf(Code);
    Check(WinHttpQueryHeaders(Request, QUERY_STATUS_CODE or QUERY_FLAG_NUMBER, nil, @Code, Size, nil));
    repeat
      Check(WinHttpReadData(Request, @Buffer, SizeOf(Buffer), Read));
      SetString(Piece, PAnsiChar(@Buffer), Read);
      Answer := Answer + Piece;
      if Length(Answer) > LfsWebAnswerMax then
        raise Exception.CreateFmt('the answer is larger than %d MB', [LfsWebAnswerMax shr 20]);
      if GetTickCount - Start > WholeTime then raise Exception.Create(ProblemText(12002));
    until Read = 0;
    Status := Code;
  finally
    if Request <> nil then WinHttpCloseHandle(Request);
    if Connection <> nil then WinHttpCloseHandle(Connection);
    if Session <> nil then WinHttpCloseHandle(Session);
  end;
end;

// A job that nobody waits for any more is freed here, any other one by TLfsWeb
function RunJob(Param: Pointer): Integer;
var
  Job: TWebJob;
begin
  Result := 0;
  Job := TWebJob(Param);
  try
    Job.Run;
  except
    on E: Exception do Job.Problem := E.Message;
  end;
  EnterCriticalSection(Lock);
  try
    Job.Told := (Job.Window <> 0) and PostMessage(Job.Window, WM_ANSWERED, 0, LPARAM(Job));
    if not Job.Told and (Job.Window = 0) then Job.Free;
  finally
    LeaveCriticalSection(Lock);
  end;
end;

{ TLfsWeb }

constructor TLfsWeb.Create;
begin
  inherited;
  FRunning := TList.Create;
  FWaiting := TList.Create;
  FWindow := LfsNewWindow(WndProc);
end;

destructor TLfsWeb.Destroy;
begin
  if Assigned(FRunning) then Forget;
  if FWindow <> 0 then Classes.DeallocateHWnd(FWindow);
  FWaiting.Free;
  FRunning.Free;
  inherited;
end;

procedure TLfsWeb.Forget;
var
  Job: TWebJob;
  Msg: TMsg;
  i: Integer;
begin
  for i := 0 to FWaiting.Count - 1 do
    TObject(FWaiting[i]).Free;
  FWaiting.Clear;
  EnterCriticalSection(Lock);
  try
    for i := 0 to FRunning.Count - 1 do
      begin
        Job := FRunning[i];
        // Its thread frees it when it is done; one that is done already is freed here, and its message taken away
        if Job.Told then Job.Free else Job.Window := 0;
      end;
  finally
    LeaveCriticalSection(Lock);
  end;
  FRunning.Clear;
  while PeekMessage(Msg, FWindow, WM_ANSWERED, WM_ANSWERED, PM_REMOVE) do ;
end;

procedure TLfsWeb.Send(const Name: string; const Url, Method, Headers: WideString; const Body: TLfsUtf8);
var
  Job: TWebJob;
  Host: string;
begin
  LoadWinHttp;
  if FWaiting.Count >= LfsWebWaitingMax then
    raise Exception.CreateFmt('%d requests wait already', [LfsWebWaitingMax]);
  Job := TWebJob.Create;
  FWaiting.Add(Job);
  SplitUrl(Url, Host, Job.Port, Job.Path);
  Job.Host := Host;
  Job.Name := Name;
  Job.Method := Method;
  Job.Headers := Headers;
  Job.Body := Body;
  Job.Window := FWindow;
  StartNext;
end;

procedure TLfsWeb.StartNext;
var
  Job: TWebJob;
  Thread: THandle;
  Id: {$IFDEF UNICODE}TThreadID{$ELSE}Cardinal{$ENDIF};
begin
  while (FWaiting.Count > 0) and (FRunning.Count < AtOnce) do
    begin
      Job := FWaiting[0];
      FWaiting.Delete(0);
      FRunning.Add(Job);
      Thread := BeginThread(nil, 0, @RunJob, Job, 0, Id);
      if Thread <> 0 then
        CloseHandle(Thread)
      else
        begin
          Job.Problem := SysErrorMessage(GetLastError);
          Job.Told := PostMessage(FWindow, WM_ANSWERED, 0, LPARAM(Job));
        end;
    end;
end;

// The handler may forget the rest, so nothing of this is used after it
procedure TLfsWeb.WndProc(var Message: TMessage);
var
  Job: TWebJob;
  Text: WideString;
begin
  if Message.Msg <> WM_ANSWERED then
    begin
      Message.Result := DefWindowProc(FWindow, Message.Msg, Message.WParam, Message.LParam);
      exit;
    end;
  Job := TWebJob(Message.LParam);
  try
    FRunning.Remove(Job);
    StartNext;
    FAnswerBytes := Job.Answer;
    if Job.Problem <> '' then
      begin
        Job.Status := 0;
        Text := LfsToWide(Job.Problem);
      end
    else
      Text := LfsUtf8ToWide(PAnsiChar(Job.Answer), Length(Job.Answer));
    try
      if Assigned(FOnAnswer) then FOnAnswer(Self, Job.Name, Job.Status, Text);
    except
      if Assigned(ApplicationHandleException) then ApplicationHandleException(Self) else raise;
    end;
  finally
    Job.Free;
  end;
end;

initialization
  InitializeCriticalSection(Lock);

// The section is not deleted: a thread may still end after this

end.
