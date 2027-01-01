{**********************************************************}
{                                                          }
{     LfsUI Studio                                         }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the GNU General Public License,       }
{     version 3 or later: see LICENSE.txt                  }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIStudio_Tools;

// The studio's functions as tools of an AI assistant: a server of the Model Context Protocol (MCP), which the
// assistants known all speak. TStudioTools has a named pipe, of this computer only; the assistant starts this program
// again with mcp=<pipe> (ToolsBridge), which has no window and passes the lines on between its standard input and
// output and the pipe. The protocol, JSON-RPC a line each, is answered by a script (Protocol). A tool itself is
// OnTool, called in the main thread, one at a time, and while the program shows a dialog or runs a test too.

interface

uses
  Windows, Messages, SysUtils, Classes, Variants, LfsTypes, LfsJs;

type
  // Tool called with Args (name=value): Answer for the assistant. An exception's message is told as the tool's error
  TStudioToolEvent = procedure(Sender: TObject; const Tool: string; Args: TStrings; var Answer: string) of object;

  TStudioTools = class
  private
    FProjectFile: string;
    FPipe: string;
    FConfigFile: string;
    FEngine: TLfsJs;
    FWindow: HWND; // the main thread's end of the requests
    FStop: THandle; // set: the threads end
    FThreads: TList;
    FOnTool: TStudioToolEvent;
    FOnConnection: TNotifyEvent;
    FNotice, FRules: string;
    FPicture: TLfsUtf8; // a PNG in base64, for the answer being made
    FClients: Integer; // the connections there are
    FTakenOver: boolean;
    FAllowed: TStringList;
    procedure WndProc(var Message: TMessage);
    function Reply(const Line: TLfsUtf8): TLfsUtf8;
    function CallTool(const Tool, Args: string; out Failed: boolean): string;
  public
    // For an assistant started on ProjectFile, '' without a project. It has no tools until Open
    constructor Create(const ProjectFile: string; OnTool: TStudioToolEvent);
    destructor Destroy; override;
    // The pipe and the settings file made, when they are not there yet
    procedure Open;
    // The project it works on; '' until there is one
    property ProjectFile: string read FProjectFile write FProjectFile;
    // Where the assistant works: the project's folder, or that of new ones
    function Folder: string;
    // The pipe's name, as mcp= takes it
    property Pipe: string read FPipe;
    // The settings of an MCP client that has the server, as Claude Code and Copilot read them; gone with this object
    property ConfigFile: string read FConfigFile;
    // Told to the assistant once, with the answer to its next call
    property Notice: string read FNotice write FNotice;
    // Told to every session of the assistant, as it connects and with each answer to project: one begun in it (/new) or
    // continued has no other instruction. Set before Open
    property Rules: string read FRules write FRules;
    // Png given to the assistant with the answer to the tool being called
    procedure GivePicture(Png: TMemoryStream);
    // An assistant is connected; OnConnection: it is now, or no longer
    function Connected: boolean;
    property OnConnection: TNotifyEvent read FOnConnection write FOnConnection;
    // The user has taken the project over from it: until it is connected afresh
    property TakenOver: boolean read FTakenOver write FTakenOver;
    // What the user has allowed it, not to be asked again: empty each time it is connected afresh
    property Allowed: TStringList read FAllowed;
  end;

// Started with mcp=<pipe>: the lines passed on until one end closes, then true
function ToolsBridge: boolean;

implementation

uses
  LfsUIRelease;

const
  PipePrefix = '\\.\pipe\';
  Connections = 4; // an assistant may start the server more than once
  ConnectTime = 5000; // ms the bridge waits for the pipe
  BufferSize = 65536;
  WM_REQUEST = WM_APP + 1;
  WM_CLIENT = WM_APP + 2; // WParam: 1 connected, 0 gone
  PIPE_REJECT_REMOTE_CLIENTS = 8;

  // request(line): the answer, '' for none; for a tool to be called a line break, then the request's id as JSON, the
  // tool and its arguments as JSON, a line each. answer(id, text, failed): the answer to that one. setRules(text): Rules
  Protocol =
    'let rules = "";'#10 +
    'function setRules(text) {'#10 +
    '  rules = text;'#10 +
    '}'#10 +
    'const line = { type: "integer", minimum: 1 };'#10 +
    'const button = { type: "integer", minimum: 0, maximum: 239, description: "Its ID in the project" };'#10 +
    'const tool = (name, description, properties = {}, required = [], readOnly = false) => ({ name, description,'#10 +
    '  inputSchema: { type: "object", properties, required },'#10 +
    '  annotations: { readOnlyHint: readOnly, destructiveHint: false, openWorldHint: false } });'#10 +
    'const TOOLS = ['#10 +
    '  tool("project", "The project open in LfsUI Studio: its file, whether it has changes that are not saved, what runs, " +'#10 +
    '    "and what the user looks at: the line and the text selected in the editor, or the screen and the elements " +'#10 +
    '    "selected in the designer. Call it first.", {}, [], true),'#10 +
    '  tool("read_project", "The project as it is in the studio now, changes that are not saved too, with line numbers.",'#10 +
    '    { part: { type: "string", enum: ["script", "test", "xml"], description: "xml: the whole file" },'#10 +
    '      from: line, to: line }, ["part"], true),'#10 +
    '  tool("resume_work", "While you are connected the project is read only for the user, who can take it over. " +'#10 +
    '    "Only when they have, and then told you to go on, call this before you change anything: " +'#10 +
    '    "their changes are saved and it is read only for them again."),'#10 +
    '  tool("save_project", "Saves the project as it is in the studio, so that the file has the user''s last changes. " +'#10 +
    '    "Do it before you change the file when project tells of changes that are not saved."),'#10 +
    '  tool("reload_project", "Call it after you changed the project''s file: the studio reads and shows it. " +'#10 +
    '    "The user is asked when changes of theirs would be lost. A run in LFS goes on with the new script. " +'#10 +
    '    "Tells when the script or the test does not compile."),'#10 +
    '  tool("open_project", "Opens a project in the studio in the place of the one open there: a new one as soon as you wrote its first " +'#10 +
    '    "version, to go on with it there. " +'#10 +
    '    "The user is asked when changes of theirs would be lost. The other tools are for this project then.",'#10 +
    '    { file: { type: "string", description: "The .lfsproj file, with its path or in the folder you were started in" } },'#10 +
    '    ["file"]),'#10 +
    '  tool("show_screen", "A picture of a screen as a player sees it in LFS, with the overlays shown at start. " +'#10 +
    '    "Look at it after you made or changed one. Its texts have the values the project starts with. " +'#10 +
    '    "What the script draws (draw) is on it while the project runs in LFS; without LFS let the test make a picture " +'#10 +
    '    "with savePicture(\"name\"), run it, and ask for that picture.",'#10 +
    '    { screen: { type: "string", description: "Its name; the one shown in the designer without it" },'#10 +
    '      alone: { type: "boolean", description: "Without the overlays" },'#10 +
    '      picture: { type: "string", description: "The name of a picture of the test''s savePicture, in the place of a screen" },'#10 +
    '      running: { type: "boolean", description: "While the project runs in LFS, in the place of a screen: all it shows this computer''s " +'#10 +
    '        "player now, the texts as they are, and a list of the buttons with their IDs" } },'#10 +
    '    [], true),'#10 +
    '  tool("check", "Compiles the script and the test and checks the whole project as it is in the studio: " +'#10 +
    '    "errors and warnings with their lines.", {}, [], true),'#10 +
    '  tool("run_test", "Runs the project''s test as it is in the studio, without LFS: what failed, and the total."),'#10 +
    '  tool("messages", "The last lines of the studio''s messages: the log of the run in LFS or of the test, the script''s " +'#10 +
    '    "log() lines and its errors.", { count: { type: "integer", minimum: 1, maximum: 500 } }, [], true),'#10 +
    '  tool("run_in_lfs", "Runs the project in the real LFS (Live for Speed), to try there what the test cannot show. " +'#10 +
    '    "The user is asked the first time for each server. LFS on this computer is started when it is not running. " +'#10 +
    '    "Run the test first. In host mode every player on the server sees the project: end it with stop as soon as you are done. " +'#10 +
    '    "Look at messages afterwards for what the script does.",'#10 +
    '    { server: { type: "string", description: "One of the servers project lists; the one chosen in the studio without it" },'#10 +
    '      keep_data: { type: "boolean", description: "The run works on a copy of the project''s data, deleted as it ends. true: on the data " +'#10 +
    '        "itself, where its records, accounts and settings stay: only when the user wants to keep what the run saves" } }),'#10 +
    '  tool("type_in_lfs", "Types a command of the project that runs in LFS, as the player of this computer would. " +'#10 +
    '    "The answers are in messages a moment later. LFS''s own commands and the chat are refused.",'#10 +
    '    { line: { type: "string", description: "/i name, or !name" } }, ["line"]),'#10 +
    '  tool("click_button", "Clicks a button of the project that runs in LFS, as the player of this computer would. " +'#10 +
    '    "show_screen with running tells which there are.",'#10 +
    '    { id: button, right: { type: "boolean" }, ctrl: { type: "boolean" }, shift: { type: "boolean" } }, ["id"]),'#10 +
    '  tool("type_in_button", "Types a text into a button to type in, of the project that runs in LFS, and confirms it.",'#10 +
    '    { id: button, text: { type: "string" } }, ["id", "text"]),'#10 +
    '  tool("screenshot_lfs", "A picture of the LFS window on this computer while the project runs in LFS: the game with all that is on it. " +'#10 +
    '    "For what show_screen with running does not show: LFS''s own picture, its messages, the buttons over it.", {}, [], true),'#10 +
    '  tool("stop", "Ends the run in LFS, or the test."),'#10 +
    '  tool("close_lfs", "Closes the LFS that run_in_lfs has started, after stop. One the user started is theirs, and stays open."),'#10 +
    '];'#10 +
    'const reply = (id, rest) => JSON.stringify({ jsonrpc: "2.0", id, ...rest });'#10 +
    'const failure = (id, code, message) => reply(id, { error: { code, message } });'#10 +
    'function request(text) {'#10 +
    '  let message;'#10 +
    '  try { message = JSON.parse(text); } catch (e) { return failure(null, -32700, "Not JSON"); }'#10 +
    '  const { id, method, params } = message ?? {};'#10 +
    '  if (id === undefined || method === undefined) return "";'#10 +
    '  switch (method) {'#10 +
    '    case "initialize":'#10 +
    '      return reply(id, { result: { protocolVersion: params?.protocolVersion ?? "2025-06-18",'#10 +
    '        capabilities: { tools: {} }, serverInfo: { name: "lfsui", version: "1.0" },'#10 +
    '        instructions: `${rules}The project open may be another than earlier in the session.` } });'#10 +
    '    case "ping":'#10 +
    '      return reply(id, { result: {} });'#10 +
    '    case "tools/list":'#10 +
    '      return reply(id, { result: { tools: TOOLS } });'#10 +
    '    case "tools/call": {'#10 +
    '      const name = params?.name;'#10 +
    '      if (!TOOLS.some((t) => t.name === name)) return failure(id, -32602, `There is no tool ${name}`);'#10 +
    '      return ["", JSON.stringify(id), name, JSON.stringify(params.arguments ?? {})].join("\n");'#10 +
    '    }'#10 +
    '  }'#10 +
    '  return failure(id, -32601, `There is no method ${method}`);'#10 +
    '}'#10 +
    'function answer(id, text, isError, data) {'#10 +
    '  const content = [{ type: "text", text }];'#10 +
    '  if (data) content.push({ type: "image", data, mimeType: "image/png" });'#10 +
    '  return reply(JSON.parse(id), { result: { content, isError } });'#10 +
    '}'#10;

type
  // A line of an assistant and the answer to it, Done when it is there
  TRequest = class
    Line, Reply: TLfsUtf8;
    Done: THandle;
    constructor Create(const ALine: TLfsUtf8);
    destructor Destroy; override;
  end;

  // The lines of a pipe or a file, whose bytes come in pieces
  TLineBuffer = class
  private
    FBytes: TLfsUtf8;
  public
    procedure Add(const Buffer; Count: Integer);
    function Next(out Line: TLfsUtf8): boolean;
  end;

  // A connection of the pipe: one assistant after the other
  TPipeThread = class(TThread)
  private
    FPipe: string;
    FWindow: HWND;
    FStop, FEvent, FHandle: THandle;
    FOverlapped: TOverlapped; // the operation that runs
    function Happens(Event: THandle): boolean;
    function Operation: POverlapped;
    function Finish(Started: BOOL; out Count: DWORD): boolean;
    function Read(var Buffer; Size: DWORD; out Count: DWORD): boolean;
    function Write(const Text: TLfsUtf8): boolean;
    procedure Serve;
  protected
    procedure Execute; override;
  public
    constructor Create(Tools: TStudioTools);
    destructor Destroy; override;
  end;

{ TRequest }

constructor TRequest.Create(const ALine: TLfsUtf8);
begin
  inherited Create;
  Line := ALine;
  Done := CreateEvent(nil, true, false, nil);
end;

destructor TRequest.Destroy;
begin
  CloseHandle(Done);
  inherited;
end;

{ TLineBuffer }

procedure TLineBuffer.Add(const Buffer; Count: Integer);
var
  Length0: Integer;
begin
  if Count <= 0 then exit;
  Length0 := Length(FBytes);
  SetLength(FBytes, Length0 + Count);
  Move(Buffer, FBytes[Length0 + 1], Count);
end;

function TLineBuffer.Next(out Line: TLfsUtf8): boolean;
var
  i: Integer;
begin
  i := Pos(TLfsUtf8(#10), FBytes);
  Result := i > 0;
  if not Result then exit;
  Line := Copy(FBytes, 1, i - 1);
  Delete(FBytes, 1, i);
end;

{ TPipeThread }

constructor TPipeThread.Create(Tools: TStudioTools);
begin
  FPipe := PipePrefix + Tools.Pipe;
  FWindow := Tools.FWindow;
  FStop := Tools.FStop;
  FEvent := CreateEvent(nil, true, false, nil);
  inherited Create(false);
end;

destructor TPipeThread.Destroy;
begin
  inherited;
  CloseHandle(FEvent);
end;

// Event waited for; false when the threads are to end first
function TPipeThread.Happens(Event: THandle): boolean;
var
  Handles: array[0..1] of THandle;
begin
  Handles[0] := FStop;
  Handles[1] := Event;
  Result := WaitForMultipleObjects(2, @Handles, false, INFINITE) = WAIT_OBJECT_0 + 1;
end;

// For the next operation of the pipe, one at a time
function TPipeThread.Operation: POverlapped;
begin
  FillChar(FOverlapped, SizeOf(FOverlapped), 0);
  FOverlapped.hEvent := FEvent;
  ResetEvent(FEvent);
  Result := @FOverlapped;
end;

// The operation Started waited for, its bytes in Count; false when it failed, or was given up as the threads are to end
function TPipeThread.Finish(Started: BOOL; out Count: DWORD): boolean;
var
  Error: DWORD;
begin
  // The last error says something of an operation only that did not succeed at once
  if Started then Error := 0 else Error := GetLastError;
  Count := 0;
  Result := Started or (Error = ERROR_PIPE_CONNECTED);
  if not Result and (Error <> ERROR_IO_PENDING) then exit;
  if not Result then
    begin
      Result := Happens(FEvent);
      if not Result then CancelIo(FHandle);
    end;
  // One given up is waited for too: FOverlapped is the pipe's until then
  if Error <> ERROR_PIPE_CONNECTED then Result := GetOverlappedResult(FHandle, FOverlapped, Count, true) and Result;
end;

function TPipeThread.Read(var Buffer; Size: DWORD; out Count: DWORD): boolean;
var
  Ignored: DWORD;
begin
  Result := Finish(ReadFile(FHandle, Buffer, Size, Ignored, Operation), Count);
end;

function TPipeThread.Write(const Text: TLfsUtf8): boolean;
var
  Sent, Count, Ignored: DWORD;
begin
  Sent := 0;
  Result := true;
  while Result and (Sent < DWORD(Length(Text))) do
    begin
      Result := Finish(WriteFile(FHandle, Text[Sent + 1], DWORD(Length(Text)) - Sent, Ignored, Operation), Count);
      Inc(Sent, Count);
    end;
end;

// The lines of an assistant until it is gone: an answer to each, an empty one where the protocol has none
procedure TPipeThread.Serve;
var
  Lines: TLineBuffer;
  Buffer: array[0..BufferSize - 1] of Byte;
  Count: DWORD;
  Line: TLfsUtf8;
  Request: TRequest;
begin
  PostMessage(FWindow, WM_CLIENT, 1, 0);
  Lines := TLineBuffer.Create;
  try
    while Read(Buffer, SizeOf(Buffer), Count) do
      begin
        Lines.Add(Buffer, Count);
        while Lines.Next(Line) do
          begin
            // Answered by the main thread. Not freed when given up: that may still have it
            Request := TRequest.Create(Line);
            if not PostMessage(FWindow, WM_REQUEST, 0, LPARAM(Request)) or not Happens(Request.Done) then exit;
            Line := Request.Reply + #10;
            Request.Free;
            if not Write(Line) then exit;
          end;
      end;
  finally
    Lines.Free;
    PostMessage(FWindow, WM_CLIENT, 0, 0);
  end;
end;

procedure TPipeThread.Execute;
var
  Ignored: DWORD;
begin
  while WaitForSingleObject(FStop, 0) <> WAIT_OBJECT_0 do
    begin
      FHandle := CreateNamedPipe(PChar(FPipe), PIPE_ACCESS_DUPLEX or FILE_FLAG_OVERLAPPED,
        PIPE_TYPE_BYTE or PIPE_REJECT_REMOTE_CLIENTS, Connections, BufferSize, BufferSize, 0, nil);
      if FHandle = INVALID_HANDLE_VALUE then exit;
      try
        if Finish(ConnectNamedPipe(FHandle, Operation), Ignored) then Serve;
      finally
        CloseHandle(FHandle);
      end;
    end;
end;

{ TStudioTools }

var
  Made: Integer; // a pipe's name is its own

constructor TStudioTools.Create(const ProjectFile: string; OnTool: TStudioToolEvent);
begin
  inherited Create;
  FAllowed := TStringList.Create;
  FProjectFile := ProjectFile;
  FOnTool := OnTool;
end;

procedure TStudioTools.Open;
const
  What = 'The tools of the assistant';
var
  Utf8: TLfsUtf8;
  Bytes: AnsiString;
  i: Integer;
begin
  if Assigned(FThreads) then exit;
  FEngine := TLfsJs.Create;
  FEngine.Load(Protocol, What);
  FEngine.Invoke('setRules', [LfsToWide(FRules)], What);
  Inc(Made);
  FPipe := Format('LfsUIStudio.%d.%d', [GetCurrentProcessId, Made]);
  FConfigFile := LfsTempFolder + FPipe + '.json';
  Utf8 := LfsToUtf8(Format(
    '{"mcpServers":{"lfsui":{"type":"stdio","command":"%s","args":["mcp=%s"],"tools":["*"]}}}',
    [StringReplace(ParamStr(0), '\', '\\', [rfReplaceAll]), FPipe]));
  SetString(Bytes, PAnsiChar(Utf8), Length(Utf8));
  LfsWriteFile(FConfigFile, Bytes);
  FWindow := LfsNewWindow(WndProc);
  FStop := CreateEvent(nil, true, false, nil);
  FThreads := TList.Create;
  for i := 1 to Connections do
    FThreads.Add(TPipeThread.Create(Self));
end;

function TStudioTools.Connected: boolean;
begin
  Result := FClients > 0;
end;

function TStudioTools.Folder: string;
begin
  if FProjectFile = '' then Result := NewProjectFolder else Result := ExtractFilePath(FProjectFile);
end;

destructor TStudioTools.Destroy;
var
  i: Integer;
begin
  if FStop <> 0 then SetEvent(FStop);
  // Each ends by itself then, and is waited for
  if Assigned(FThreads) then
    for i := 0 to FThreads.Count - 1 do
      TObject(FThreads[i]).Free;
  FThreads.Free;
  if FWindow <> 0 then Classes.DeallocateHWnd(FWindow);
  if FStop <> 0 then CloseHandle(FStop);
  if FConfigFile <> '' then DeleteFile(FConfigFile);
  FEngine.Free;
  FAllowed.Free;
  inherited;
end;

procedure TStudioTools.WndProc(var Message: TMessage);
var
  Request: TRequest;
begin
  if Message.Msg = WM_CLIENT then
    begin
      if Message.WParam = 1 then Inc(FClients) else Dec(FClients);
      // The first one, or the last one gone; an assistant may have several
      if FClients > Integer(Message.WParam) then exit;
      FTakenOver := false;
      FAllowed.Clear;
      if Assigned(FOnConnection) then FOnConnection(Self);
      exit;
    end;
  if Message.Msg <> WM_REQUEST then
    begin
      Message.Result := DefWindowProc(FWindow, Message.Msg, Message.WParam, Message.LParam);
      exit;
    end;
  Request := TRequest(Message.LParam);
  try
    Request.Reply := Reply(Request.Line);
  finally
    SetEvent(Request.Done);
  end;
end;

// The answer to a line, '' for none
function TStudioTools.Reply(const Line: TLfsUtf8): TLfsUtf8;
var
  Value: Variant;
  Parts: TStringList;
  Text: string;
  Failed: boolean;
begin
  Result := '';
  if not FEngine.Call('request', [LfsUtf8ToWide(PAnsiChar(Line), Length(Line))], Value) then exit;
  Result := LfsWideToUtf8(FEngine.CallText);
  if Copy(Result, 1, 1) <> #10 then exit;
  Parts := TStringList.Create;
  try
    Parts.Text := LfsFromWide(FEngine.CallText);
    Text := CallTool(Parts[2], Parts[3], Failed);
    FEngine.Call('answer', [LfsToWide(Parts[1]), LfsToWide(Text), Failed,
      LfsUtf8ToWide(PAnsiChar(FPicture), Length(FPicture))], Value);
    FPicture := '';
    Result := LfsWideToUtf8(FEngine.CallText);
  finally
    Parts.Free;
  end;
end;

procedure TStudioTools.GivePicture(Png: TMemoryStream);
var
  Bytes: AnsiString;
begin
  SetString(Bytes, PAnsiChar(Png.Memory), Png.Size);
  FPicture := TLfsUtf8(LfsBase64(Bytes));
end;

function TStudioTools.CallTool(const Tool, Args: string; out Failed: boolean): string;
var
  Names: TStringList;
  Values: TLfsJsValues;
  i: Integer;
begin
  Result := '';
  Failed := false;
  Names := TStringList.Create;
  try
    try
      Values := LfsJsFields(Args, Names);
      for i := 0 to Names.Count - 1 do
        Names[i] := Names[i] + '=' + VarToStr(Values[i]);
      FOnTool(Self, Tool, Names, Result);
      if Tool = 'project' then Result := FRules + #10 + Result;
    except
      on E: Exception do
        begin
          Failed := true;
          Result := E.Message;
        end;
    end;
    if FNotice <> '' then Result := Result + #10 + FNotice;
    FNotice := '';
  finally
    Names.Free;
  end;
end;

{ The bridge }

function ToolsBridge: boolean;
var
  Name: string;
  Pipe, Input, Output: THandle;
  FromInput, FromPipe: TLineBuffer;
  Line: TLfsUtf8;
  Start: DWORD;

  function Receive(Source: THandle; Lines: TLineBuffer): boolean;
  var
    Buffer: array[0..BufferSize - 1] of Byte;
    Count: DWORD;
  begin
    Result := true;
    while Result and not Lines.Next(Line) do
      begin
        Result := ReadFile(Source, Buffer, SizeOf(Buffer), Count, nil) and (Count > 0);
        if Result then Lines.Add(Buffer, Count);
      end;
  end;

  function Send(Target: THandle): boolean;
  var
    Count: DWORD;
  begin
    Line := Line + #10;
    Result := WriteFile(Target, Line[1], Length(Line), Count, nil);
  end;

begin
  Name := LfsParamValue('mcp');
  Result := Name <> '';
  if not Result then exit;
  // From settings with the pipe as a variable, which the client has not filled in
  if Pos('$', Name) > 0 then Name := SysUtils.GetEnvironmentVariable('LFSUI_PIPE');
  Name := PipePrefix + Name;
  Start := GetTickCount;
  repeat
    Pipe := CreateFile(PChar(Name), GENERIC_READ or GENERIC_WRITE, 0, nil, OPEN_EXISTING, 0, 0);
    if Pipe = INVALID_HANDLE_VALUE then Sleep(50);
  until (Pipe <> INVALID_HANDLE_VALUE) or (GetTickCount - Start > ConnectTime);
  ExitCode := 1;
  if Pipe = INVALID_HANDLE_VALUE then exit;
  Input := GetStdHandle(STD_INPUT_HANDLE);
  Output := GetStdHandle(STD_OUTPUT_HANDLE);
  FromInput := TLineBuffer.Create;
  FromPipe := TLineBuffer.Create;
  try
    // A line there, its answer back
    while Receive(Input, FromInput) do
      if not (Send(Pipe) and Receive(Pipe, FromPipe)) then exit
      else if (Line <> '') and not Send(Output) then break;
    ExitCode := 0;
  finally
    FromPipe.Free;
    FromInput.Free;
    CloseHandle(Pipe);
  end;
end;

end.
