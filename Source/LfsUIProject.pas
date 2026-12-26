unit LfsUIProject;

{$INCLUDE .\LfsDefines.inc}

// In-game screens made of button layouts (.lfsui files of LfsUI Studio), shown to each
// connection on its own through a TLfsUI (LfsUI).
// - A menu is one at a time on a connection: showing another puts it over the one shown, which
//   Back brings back. An overlay (a HUD) stays on with whichever menu is shown.
// - Each connection has a session (TLfsUISession): its menus, its overlays and its values, the
//   {name} placeholders of the layouts' texts and captions; a value changed sends only the
//   buttons whose text changed, as text updates. The values of the component are those of every
//   session (a session's own come first), then {user} and {player}, then OnPlaceholder.
// - onclick and ontype of an element name actions, several separated by ';': goto:Name (shows
//   a screen), back, close (every menu), overlay:Name (an overlay on or off), set:name=value
//   (onclick) or set:name (ontype: the text typed), and published methods of the owner (the
//   form) with the signatures of TLfsButtonClickEvent / TLfsButtonTypeEvent, as TLfsUI.SendUI
//   calls them; their Sender is the button shown, valid during the call. They are checked when
//   a screen is shown.
// - A chat message starting with the Prefix of the InSim (TLfsInSim.Prefix, which LFS also keeps
//   for the program), or /i in LFS, followed by a screen's Command shows that screen to the
//   connection that typed it (OnCommand first); without a Prefix only /i.
// - The sessions follow LFS: a connection leaving ends its own, SHIFT+B / SHIFT+I takes the
//   buttons off its screen until they are asked for again, and a reconnection shows them again.
//   A program with AF_ISF_LOCAL reaches only the screen of its own computer (UCID 0).
// - Screens shown together need ClickIDs of their own: showing one that shares a ClickID with
//   another shown raises ELfsUIProject, as does an action that does not resolve.
// - A project (.lfsproj, LoadFromFile / SaveToFile, ProjectFile) holds the screens, each
//   with its own layout, the values of every session, the script, its test, and the breakpoints and watches of both
//   in one file.

interface

uses
  SysUtils, Classes, XMLIntf, InSim, LfsTypes, LfsInSim, LfsUI, LfsUILayout;

type
  ELfsUIProject = class(Exception);

  TLfsUIScreenKind = (skMenu, skOverlay);

  // What the actions and texts of the elements name: a screen (goto:, overlay:), a value (set:, {name}), a function
  TLfsUIReference = (urScreen, urValue, urFunction);

  TLfsUIProject = class;
  TLfsUISession = class;
  TLfsUIProjectHook = class;

  TLfsUIScreen = class(TCollectionItem)
  private
    FName: string;
    FFileName: string;
    FKind: TLfsUIScreenKind;
    FCommand: string;
    FAutoShow: boolean;
    FLoaded: TLfsUILayout; // read from FileName or the project
    procedure SetFileName(const Value: string);
  protected
    function GetDisplayName: string; override;
  public
    destructor Destroy; override;
    procedure Assign(Source: TPersistent); override;
    function Project: TLfsUIProject;
    // The layout shown: read from FileName when first wanted, or the project's; empty when the
    // screen has neither
    function Source: TLfsUILayout;
    // FileName is read again when next wanted (a screen without one keeps its layout)
    procedure Reload;
  published
    property Name: string read FName write FName;
    // A .lfsui file, a relative name from the program's folder
    property FileName: string read FFileName write SetFileName;
    property Kind: TLfsUIScreenKind read FKind write FKind default skMenu;
    // The chat command that shows the screen, without the prefix (menu for !menu or /i menu)
    property Command: string read FCommand write FCommand;
    // Shown to every connection the program reaches when it connects and when one joins
    property AutoShow: boolean read FAutoShow write FAutoShow default false;
  end;

  TLfsUIScreenItems = class(TOwnedCollection)
  private
    function GetItem(Index: Integer): TLfsUIScreen;
  public
    function Add: TLfsUIScreen;
    // A new screen named Base, or Base with the lowest number no screen has (Screen2, Screen3...)
    function AddNamed(const Base: string): TLfsUIScreen;
    // A new screen of a layout file (FileName), named after the file, its layout read; an error leaves no screen
    function AddLayoutFile(const FileName: string): TLfsUIScreen;
    // Base, or Base with the lowest number that no screen has
    function UniqueName(const Base: string): string;
    // The screen by its name (any case); nil for none
    function Find(const Name: string): TLfsUIScreen;
    // The screen by its Command (any case); nil for none (or an empty command)
    function FindCommand(const Command: string): TLfsUIScreen;
    // Raises ELfsUIProject when Screen (nil for a new one) cannot take the name and the command:
    // an empty name, or a name or command another screen has
    procedure CheckSettings(Screen: TLfsUIScreen; const Name, Command: string);
    property Items[Index: Integer]: TLfsUIScreen read GetItem; default;
  end;

  TLfsUISession = class
  private
    FProject: TLfsUIProject;
    FUCID: Byte;
    FUserName: string;
    FAdmin: boolean;
    FPlayerName: string;
    FMenus: TList; // the menus shown, the current one last
    FOverlays: TList;
    FValues: TStringList;
    FShown: TLfsUIShown;
    FButtons: array[0..CLICKID_MAX] of TLfsButton; // the buttons shown
    FScreenOf: array[0..CLICKID_MAX] of TLfsUIScreen;
    FHidden: boolean; // SHIFT+B / SHIFT+I took the buttons off the screen
    FUpdateCount: Integer;
    FPending: boolean;
    FData: Pointer;
    FTag: Integer;
    function GetMenu: TLfsUIScreen;
    function GetLanguage: string;
    function GetValue(const Name: string): string;
    procedure SetValue(const Name, Value: string);
    procedure ValuesChange(Sender: TObject);
    function Lookup(const Name: string; var Value: string): boolean;
    procedure CheckTogether(Menu: TLfsUIScreen; Overlays: TList);
    procedure ScreenChanged(Screen: TLfsUIScreen; Shown: boolean);
    procedure Render;
    procedure FreeButtons;
    procedure Forget(Screen: TLfsUIScreen);
    procedure TakeNames;
  public
    constructor Create(Project: TLfsUIProject; UCID: Byte);
    destructor Destroy; override;
    // A menu over the one shown (back to it when it was shown before), an overlay on
    procedure Show(const Name: string); overload;
    procedure Show(Screen: TLfsUIScreen); overload;
    // An overlay off; a menu off with those shown over it
    procedure Hide(const Name: string); overload;
    procedure Hide(Screen: TLfsUIScreen); overload;
    // The menu shown before the current one
    procedure Back;
    // Every menu off (the overlays stay)
    procedure Close;
    function Showing(const Name: string): boolean;
    // Changes between BeginUpdate and EndUpdate are sent once, at the last EndUpdate
    procedure BeginUpdate;
    procedure EndUpdate;
    // Sends what changed
    procedure Update;
    // Every button again (LFS lost them)
    procedure Refresh;
    // The button shown with ClickID, and its screen; nil for none
    function Button(ClickID: Byte): TLfsButton;
    function ScreenOf(ClickID: Byte): TLfsUIScreen;
    property Project: TLfsUIProject read FProject;
    property UCID: Byte read FUCID;
    property UserName: string read FUserName;
    // An admin of the server, as LFS last told the connection (IS_NCN)
    property Admin: boolean read FAdmin;
    property PlayerName: string read FPlayerName;
    // The language of their LFS (LfsLanguages), told by LFS to a host, just after the connection came (IS_NCI); else ''
    property Language: string read GetLanguage;
    // The current menu, nil for none
    property Menu: TLfsUIScreen read GetMenu;
    // name=value: the placeholders of this connection; a change is sent
    property Values: TStringList read FValues;
    // One value, empty for one not set (an empty value stays set)
    property Value[const Name: string]: string read GetValue write SetValue; default;
    property Data: Pointer read FData write FData;
    property Tag: Integer read FTag write FTag;
  end;

  TLfsUISessionEvent = procedure(Sender: TObject; Session: TLfsUISession) of object;
  TLfsUIScreenEvent = procedure(Sender: TObject; Session: TLfsUISession;
    Screen: TLfsUIScreen) of object;
  TLfsUIScreenClickEvent = procedure(Sender: TObject; Session: TLfsUISession;
    Button: TLfsButton; CFlags: Byte) of object;
  TLfsUIScreenTypeEvent = procedure(Sender: TObject; Session: TLfsUISession;
    Button: TLfsButton; const Text: string) of object;
  TLfsUIPlaceholderEvent = procedure(Sender: TObject; Session: TLfsUISession;
    const Name: string; var Value: string; var Found: boolean) of object;
  TLfsUICommandEvent = procedure(Sender: TObject; Session: TLfsUISession;
    const Command, Params: string; var Handled: boolean) of object;

  // A line of a script where a debugger stops
  TLfsUIBreakpoint = class(TCollectionItem)
  public
    Line: Integer; // from 1
    Enabled: boolean; // off: kept, not stopped at
    Condition: string; // stopped at only when it is true; '' for none
  end;

  // What a debugger keeps of a script, saved with the project
  TLfsUIDebugMarks = class
  private
    FBreakpoints: TCollection;
    FWatches: TStringList;
    function GetBreakpoint(Index: Integer): TLfsUIBreakpoint;
    function GetCount: Integer;
    function GetWatches: TStrings;
    procedure Read(Node: IXMLNode);
    procedure Write(Parent: IXMLNode; const Tag: string);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure ClearBreakpoints;
    procedure AddBreakpoint(Line: Integer; Enabled: boolean; const Condition: string);
    property Breakpoints[Index: Integer]: TLfsUIBreakpoint read GetBreakpoint;
    property BreakpointCount: Integer read GetCount;
    // The expressions to work out at each pause
    property Watches: TStrings read GetWatches;
  end;

  TLfsUIProject = class(TLfsUILayoutSource)
  private
    FScreens: TLfsUIScreenItems;
    FHook: TLfsUIProjectHook;
    FEdited: TLfsUIScreen;
    FLfsUI: TLfsUI;
    FLink: TLfsUILink;
    FSessions: TList;
    FValues: TStringList;
    FScript, FTest: TStrings;
    FScriptMarks, FTestMarks: TLfsUIDebugMarks;

    // With AF_ISF_LOCAL: this computer's connection on the host (0 in single player, and until it
    // is known: a /i or prefix command gives it, as does a connection LFS calls not remote)
    FLocalUCID: Byte;
    FUserNames: array[Byte] of string;
    FAdmins: set of Byte;
    FPlayerNames: array[Byte] of string;
    FLanguages: array[Byte] of string;
    FOnSessionStart: TLfsUISessionEvent;
    FOnSessionEnd: TLfsUISessionEvent;
    FOnShow: TLfsUIScreenEvent;
    FOnHide: TLfsUIScreenEvent;
    FOnClick: TLfsUIScreenClickEvent;
    FOnType: TLfsUIScreenTypeEvent;
    FOnPlaceholder: TLfsUIPlaceholderEvent;
    FOnCommand: TLfsUICommandEvent;

    FProjectFile: string;
    FFileName: string;
    FOverlayMove: string;
    FMoveX, FMoveY: Integer; // of FOverlayMove
    procedure SetOverlayMove(const Value: string);
    procedure MoveOverlay(Button: TLfsButton);
    procedure SetScreens(const Value: TLfsUIScreenItems);
    procedure SetLfsUI(const Value: TLfsUI);
    procedure SetValues(const Value: TStrings);
    function GetValues: TStrings;
    procedure SetScript(const Value: TStrings);
    procedure SetTest(const Value: TStrings);
    function GetValue(const Name: string): string;
    procedure SetValue(const Name, Value: string);
    procedure SetProjectFile(const Value: string);
    procedure SetEdited(const Value: TLfsUIScreen);
    procedure LoadProject;
    function GetSession(Index: Integer): TLfsUISession;
    function GetSessionCount: Integer;
    procedure ValuesChange(Sender: TObject);
    procedure LinkInSim;
    // The Prefix of the InSim of LfsUI (a chat line starting with it is a command); #0 for none
    function CommandPrefix: Char;
    procedure PacketReceived(const Packet);
    procedure HandlePacket(const Packet);
    procedure Connected;
    procedure Disconnected;
    procedure Joined(const Packet: IS_NCN);
    function NewNames(UCID: Byte): boolean;
    procedure EndSession(Session: TLfsUISession);
    procedure Pressed(UCID, ClickID: Byte; IsType: boolean; CFlags: Byte; const Text: string);
    // Here: a command only this computer can have typed (/i, a prefix line)
    procedure Command(UCID: Byte; const Text: string; Here: boolean);
    procedure SetLocalUCID(UCID: Byte);
    procedure RunActions(Session: TLfsUISession; Button: TLfsButton; const Actions: string;
      IsType: boolean; CFlags: Byte; const Text: string);
    procedure CheckActions(Screen: TLfsUIScreen; const Actions: string);
    procedure ScreenGone(Screen: TLfsUIScreen);
    procedure ReadDocument(Doc: IXMLDocument; const Source, NewFileName: string);
    function WriteDocument: IXMLDocument;
  protected
    procedure Loaded; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    function GetLayout: TLfsUILayout; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // The screen edited (a designer of the screens): the views linked by their Project show its
    // layout (Layout), none for nil. A screen removed is no longer edited.
    property Edited: TLfsUIScreen read FEdited write SetEdited;
    // The session of a connection, made when it has none (UCID 0 - 254)
    function Session(UCID: Byte): TLfsUISession;
    // The session of a connection; nil for none
    function Find(UCID: Byte): TLfsUISession;
    // The overlays shown elsewhere than their layouts have them: '0,8', to the right and down in LFS's units (0 to
    // 200), up to the screen's edges; '' for none. For projects that run at once and have their HUDs at the same
    // place. It is not saved
    property OverlayMove: string read FOverlayMove write SetOverlayMove;
    // On a connection's session; 255: on each connection the program reaches
    procedure Show(UCID: Byte; const Name: string);
    procedure Hide(UCID: Byte; const Name: string);
    procedure Close(UCID: Byte);
    // The screen's layout and actions, raising ELfsUIProject (or ELfsUI) for what is wrong
    procedure Check(Screen: TLfsUIScreen);
    // The names of Values and of every {name} in the screens' texts and captions, sorted, each once
    procedure GetPlaceholders(Names: TStrings);
    // The actions an element's click (Typed false) or typed text can take, to choose from: set:name for each
    // placeholder (a text typed), goto:Screen for each screen and overlay:Name for each overlay, back, close, then
    // set:name= for each placeholder (a click)
    procedure GetActionSuggestions(Typed: boolean; Items: TStrings);
    // The first of an element's Actions that is none of a project's own (goto:, back, set: ...): the function it
    // calls; '' for none
    class function ActionMethod(const Actions: string): string;
    // Every element that names Name made to name NewName, a step to undo in each layout, or (Count) only counted; how
    // many texts and handlers. The screen or the value itself keeps its name
    function RenameReferences(Kind: TLfsUIReference; const Name, NewName: string; Count: boolean = false): Integer;
    // Whether the program can show buttons on the connection (only 0 with AF_ISF_LOCAL)
    function Reaches(UCID: Byte): boolean;
    // A screen's Command as it is typed in LFS: with the Prefix of the InSim (!menu), else /i menu
    function CommandText(const Command: string): string;
    // A local program (AF_ISF_LOCAL): it reaches only this computer's screen, session 0
    function Local: boolean;
    // The session of a connection as LFS names it (a host's id): with AF_ISF_LOCAL 0 for this
    // computer's connection; -1 for one the program does not reach
    function SessionUCID(UCID: Byte): Integer;
    // The player name of a connection as LFS numbers it, one the program does not reach too; '' for none
    function ConnectionName(UCID: Byte): string;
    // A chat line that starts with the Prefix of the InSim: a command
    function IsCommandLine(const Text: string): boolean;
    // Its TLfsUI is connected
    function Active: boolean;
    // Every session sends every button again
    procedure Refresh;
    // The places of the overlays shown at start, one for each of their buttons, in LFS's units
    function StartOverlays: TLfsRects;
    // Every session sends what changed (a screen's layout changed)
    procedure Update;
    // A project (.lfsproj): the screens, each with its kind, command, AutoShow and
    // layout, Values, Script and Test, ScriptMarks and TestMarks. Loading replaces them (the sessions lose screens that
    // are gone);
    // saving makes the layouts the project's (FileName cleared, the layouts not modified), and keeps the file there
    // was as Backup when that is given.
    procedure LoadFromFile(const FileName: string);
    procedure SaveToFile(const FileName: string; const Backup: string = '');
    // A copy of the project as it is now, which stays as modified as it is; read again it is the project of OfFile
    // ('': of none)
    procedure SaveCopy(const FileName: string);
    procedure LoadCopy(const FileName, OfFile: string);
    // A project's text (a .lfsproj's), read as LoadFromFile reads a file; no FileName (a new project)
    procedure LoadFromXML(const Xml: string);
    // The project as it is now, as the text of its file
    function AsXML: WideString;
    // No screens, no values, no script, no test and no file; none edited
    procedure Clear;
    // The project's file, as last loaded or saved (full path); '' for none
    property FileName: string read FFileName;
    // Whether FileName is a project LoadFromFile reads (an XML file with its root): false for
    // a layout (.lfsui), any other file and one that is not there
    class function IsProjectFile(const FileName: string): boolean;
    property Sessions[Index: Integer]: TLfsUISession read GetSession;
    property SessionCount: Integer read GetSessionCount;
    // The breakpoints and watches of Script and of Test; the component only keeps them
    property ScriptMarks: TLfsUIDebugMarks read FScriptMarks;
    property TestMarks: TLfsUIDebugMarks read FTestMarks;
    // One value of every session, empty for one not set
    property Value[const Name: string]: string read GetValue write SetValue;
  published
    property LfsUI: TLfsUI read FLfsUI write SetLfsUI;
    property Screens: TLfsUIScreenItems read FScreens write SetScreens;
    // name=value: the placeholders of every session; a change is sent
    property Values: TStrings read GetValues write SetValues;

    // The project's script, in JavaScript: what a program running the screens may run
    // (TLfsUIProjectRunner, LfsUIRunner); the component only keeps it
    property Script: TStrings read FScript write SetScript;
    // The test of the project, in JavaScript (TLfsUIProjectTest runs it); the component only keeps it
    property Test: TStrings read FTest write SetTest;
    // A project read at run time (a relative name from the program's folder), instead
    // of the screens and values set on the form
    property ProjectFile: string read FProjectFile write SetProjectFile;
    property OnSessionStart: TLfsUISessionEvent read FOnSessionStart write FOnSessionStart;
    property OnSessionEnd: TLfsUISessionEvent read FOnSessionEnd write FOnSessionEnd;
    // A screen came on or went off a connection's screen
    property OnShow: TLfsUIScreenEvent read FOnShow write FOnShow;
    property OnHide: TLfsUIScreenEvent read FOnHide write FOnHide;
    // A button of a screen clicked, a text typed: after the element's actions
    property OnClick: TLfsUIScreenClickEvent read FOnClick write FOnClick;
    property OnType: TLfsUIScreenTypeEvent read FOnType write FOnType;
    // A placeholder that no value gives
    property OnPlaceholder: TLfsUIPlaceholderEvent read FOnPlaceholder write FOnPlaceholder;
    // A command typed; Handled leaves out the screen of that command
    property OnCommand: TLfsUICommandEvent read FOnCommand write FOnCommand;
  end;

  // A component that takes part in what the project does (its Project; a TLfsUIProject has one at
  // most), called ahead of its events: TLfsUIProjectRunner runs the project's script with them. Each
  // method does nothing by default.
  TLfsUIProjectHook = class(TComponent)
  private
    FProject: TLfsUIProject;
    procedure SetProject(const Value: TLfsUIProject);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    // The project's TLfsUI connected (IS_VER), whoever activated its InSim: ahead of the sessions
    // shown again and started
    procedure ProjectConnected; virtual;
    // The project's TLfsUI disconnected: after every session ended
    procedure ProjectDisconnected; virtual;
    procedure SessionStart(Session: TLfsUISession); virtual;
    procedure SessionEnd(Session: TLfsUISession); virtual;
    // A connection has another player name now, one the program does not reach too (its session -1)
    procedure Renamed(UCID: Integer; const Name, OldName: string); virtual;
    procedure ScreenShown(Session: TLfsUISession; Screen: TLfsUIScreen; Shown: boolean); virtual;
    // A button clicked (CFlags) or its text typed (IsType, Text), after its actions
    procedure Pressed(Session: TLfsUISession; Button: TLfsButton; IsType: boolean; CFlags: Byte;
      const Text: string); virtual;
    procedure Command(Session: TLfsUISession; const Command, Params: string;
      var Handled: boolean); virtual;
    procedure Placeholder(Session: TLfsUISession; const Name: string; var Value: string;
      var Found: boolean); virtual;
    // Takes the names in the actions that are no action (TakesMethods: they are not checked as
    // the owner's methods); true when it ran it, else the owner's method does. A click gives
    // CFlags (Text empty), a text typed Text (CFlags 0).
    function TakesMethods: boolean; virtual;
    function Method(Session: TLfsUISession; Button: TLfsButton; const Name: string; CFlags: Byte;
      const Text: string): boolean; virtual;
    property Project: TLfsUIProject read FProject write SetProject;
  public
    destructor Destroy; override;
  end;

const
  // The kinds of screens as a project names them
  LfsUIScreenKindNames: array[TLfsUIScreenKind] of string = ('menu', 'overlay');
  // The placeholders LFS gives a session: its connection's user name and player name
  LfsUIUserPlaceholder = 'user';
  LfsUIPlayerPlaceholder = 'player';

// The command typed in LFS a packet has: a line of /i (IS_III), with or without the prefix before it, or a chat line
// that starts with it (IS_MSO); '' for none. Both have the connection's UCID at the same place
function LfsUITypedCommand(const Packet; Prefix: Char): string;
// It was typed on this computer, or for a host's InSim to hear: no chat line another InSim program hears too
function LfsUITypedHere(const Packet): boolean;
// What a chat line says, after its driver's name: LFS text, whatever code page the name left it in
function LfsChatText(const Packet: IS_MSO): string;

implementation

uses
  Variants, Math;

const
  ProjectTag = 'project';
  ScreenTag = 'screen';
  ValueTag = 'value';
  ScriptTag = 'script';
  TestTag = 'test';
  // The debugger's part: <debug>, in it <script> and <test> with a <breakpoint> and a <watch> each
  DebugTag = 'debug';
  BreakpointTag = 'breakpoint';
  WatchTag = 'watch';
  ActionGoto = 'goto';
  ActionBack = 'back';
  ActionClose = 'close';
  ActionOverlay = 'overlay';
  ActionSet = 'set';

// The root of a project's document, nil when the document is no project
function ProjectRoot(const Doc: IXMLDocument): IXMLNode;
begin
  Result := Doc.DocumentElement;
  if Assigned(Result) and (Result.NodeName <> ProjectTag) then Result := nil;
end;

// name=value in List, replacing the value there is; an empty value stays in the list
procedure SetListValue(List: TStrings; const Name, Value: string);
var
  i: Integer;
begin
  i := List.IndexOfName(Name);
  if i < 0 then
    List.Add(Name + '=' + Value)
  else if List.ValueFromIndex[i] <> Value then
    List[i] := Name + '=' + Value;
end;

function ListValue(List: TStrings; const Name: string): string;
begin
  if not LfsFindValue(List, Name, Result) then Result := '';
end;

// A set: action's argument as the name and the value after the '='
procedure SetParts(const Arg: string; out Name, Value: string);
var
  i: Integer;
begin
  i := Pos('=', Arg + '=');
  Name := Trim(Copy(Arg, 1, i - 1));
  Value := Copy(Arg, i + 1, MaxInt);
end;

// The actions of an onclick or ontype, separated by ';'
procedure SplitActions(const Actions: string; List: TStrings);
var
  Rest: string;
  i: Integer;
begin
  List.Clear;
  Rest := Actions;
  while Rest <> '' do
    begin
      i := Pos(';', Rest);
      if i = 0 then i := Length(Rest) + 1;
      if Trim(Copy(Rest, 1, i - 1)) <> '' then List.Add(Trim(Copy(Rest, 1, i - 1)));
      Delete(Rest, 1, i);
    end;
end;

// An action as its verb (lower case) and what follows the ':'; a method has no verb
procedure ActionParts(const Action: string; out Verb, Arg: string);
var
  i: Integer;
begin
  i := Pos(':', Action);
  if i > 0 then
    begin
      Verb := LowerCase(Trim(Copy(Action, 1, i - 1)));
      Arg := Trim(Copy(Action, i + 1, MaxInt));
    end
  else if SameText(Action, ActionBack) or SameText(Action, ActionClose) then
    begin
      Verb := LowerCase(Action);
      Arg := '';
    end
  else
    begin
      Verb := '';
      Arg := Action;
    end;
end;

{ TLfsUIScreen }

destructor TLfsUIScreen.Destroy;
begin
  if (Project <> nil) then Project.ScreenGone(Self);
  FLoaded.Free;
  inherited;
end;

procedure TLfsUIScreen.Assign(Source: TPersistent);
begin
  if Source is TLfsUIScreen then
    begin
      Name := TLfsUIScreen(Source).Name;
      FileName := TLfsUIScreen(Source).FileName;
      Kind := TLfsUIScreen(Source).Kind;
      Command := TLfsUIScreen(Source).Command;
      AutoShow := TLfsUIScreen(Source).AutoShow;
    end
  else
    inherited;
end;

function TLfsUIScreen.GetDisplayName: string;
begin
  if FName <> '' then Result := FName else Result := inherited GetDisplayName;
end;

function TLfsUIScreen.Project: TLfsUIProject;
begin
  if Assigned(Collection) then
    Result := TLfsUIProject(TLfsUIScreenItems(Collection).Owner)
  else
    Result := nil;
end;

procedure TLfsUIScreen.SetFileName(const Value: string);
begin
  if Value = FFileName then exit;
  FFileName := Value;
  Reload;
end;

procedure TLfsUIScreen.Reload;
begin
  if FFileName <> '' then FreeAndNil(FLoaded);
end;

function TLfsUIScreen.Source: TLfsUILayout;
begin
  if FLoaded = nil then
    begin
      FLoaded := TLfsUILayout.Create(nil);
      try
        if FFileName <> '' then FLoaded.LoadFromFile(LfsProgramFile(FFileName));
      except
        FreeAndNil(FLoaded);
        raise;
      end;
    end;
  Result := FLoaded;
end;

{ TLfsUIScreenItems }

function TLfsUIScreenItems.Add: TLfsUIScreen;
begin
  Result := TLfsUIScreen(inherited Add);
end;

function TLfsUIScreenItems.UniqueName(const Base: string): string;
var
  Names: TStringList;
  i: Integer;
begin
  Names := TStringList.Create;
  try
    for i := 0 to Count - 1 do Names.Add(Items[i].Name);
    Result := LfsUniqueName(Base, Names);
  finally
    Names.Free;
  end;
end;

function TLfsUIScreenItems.AddNamed(const Base: string): TLfsUIScreen;
begin
  Result := Add;
  Result.Name := UniqueName(Base);
end;

function TLfsUIScreenItems.AddLayoutFile(const FileName: string): TLfsUIScreen;
begin
  Result := AddNamed(LfsFileTitle(FileName));
  Result.FileName := FileName;
  try
    Result.Source;
  except
    Result.Free;
    raise;
  end;
end;

function TLfsUIScreenItems.GetItem(Index: Integer): TLfsUIScreen;
begin
  Result := TLfsUIScreen(inherited Items[Index]);
end;

function TLfsUIScreenItems.Find(const Name: string): TLfsUIScreen;
var
  i: Integer;
begin
  for i := 0 to Count - 1 do
    begin
      Result := Items[i];
      if SameText(Result.Name, Name) then exit;
    end;
  Result := nil;
end;

function TLfsUIScreenItems.FindCommand(const Command: string): TLfsUIScreen;
var
  i: Integer;
begin
  Result := nil;
  if Command = '' then exit;
  for i := 0 to Count - 1 do
    if SameText(Items[i].Command, Command) then
      begin
        Result := Items[i];
        exit;
      end;
end;

// The name and the command trimmed, as the screen keeps them
procedure TLfsUIScreenItems.CheckSettings(Screen: TLfsUIScreen; const Name, Command: string);

  function Other(Found: TLfsUIScreen): boolean;
  begin
    Result := Assigned(Found) and (Found <> Screen);
  end;

var
  NewName, NewCommand: string;
  Found: TLfsUIScreen;
begin
  NewName := Trim(Name);
  NewCommand := Trim(Command);
  if NewName = '' then
    raise ELfsUIProject.Create('The screen needs a name: goto: and overlay: find it by it.');
  if Other(Find(NewName)) then
    raise ELfsUIProject.CreateFmt('Another screen is named %s.', [NewName]);
  Found := FindCommand(NewCommand);
  if Other(Found) then
    raise ELfsUIProject.CreateFmt('Screen %s has the command %s.', [Found.DisplayName, NewCommand]);
end;

{ TLfsUISession }

constructor TLfsUISession.Create(Project: TLfsUIProject; UCID: Byte);
begin
  inherited Create;
  FProject := Project;
  FUCID := UCID;
  FMenus := TList.Create;
  FOverlays := TList.Create;
  FValues := TStringList.Create;
  FValues.OnChange := ValuesChange;
  FShown := TLfsUIShown.Create;
end;

destructor TLfsUISession.Destroy;
begin
  FreeButtons;
  FShown.Free;
  FValues.Free;
  FOverlays.Free;
  FMenus.Free;
  inherited;
end;

procedure TLfsUISession.FreeButtons;
var
  i: Integer;
begin
  for i := 0 to CLICKID_MAX do
    begin
      FreeAndNil(FButtons[i]);
      FScreenOf[i] := nil;
    end;
end;

function TLfsUISession.GetMenu: TLfsUIScreen;
begin
  if FMenus.Count > 0 then Result := FMenus.Last else Result := nil;
end;

function TLfsUISession.GetValue(const Name: string): string;
begin
  Result := ListValue(FValues, Name);
end;

procedure TLfsUISession.SetValue(const Name, Value: string);
begin
  SetListValue(FValues, Name, Value);
end;

procedure TLfsUISession.ValuesChange(Sender: TObject);
begin
  Update;
end;

function TLfsUISession.GetLanguage: string;
begin
  Result := FProject.FLanguages[FUCID];
end;

// The names of its connection, as LFS last gave them (this computer's, for a local program's 0)
procedure TLfsUISession.TakeNames;
var
  UCID: Byte;
begin
  UCID := FUCID;
  if FProject.Local then UCID := FProject.FLocalUCID;
  FUserName := FProject.FUserNames[UCID];
  FAdmin := UCID in FProject.FAdmins;
  FPlayerName := FProject.FPlayerNames[UCID];
end;

// After the session's own values: those of every session, the names, then OnPlaceholder
function TLfsUISession.Lookup(const Name: string; var Value: string): boolean;
begin
  Result := LfsFindValue(FProject.FValues, Name, Value);
  if Result then exit;
  if SameText(Name, LfsUIUserPlaceholder) then
    begin
      Value := FUserName;
      Result := true;
    end
  else if SameText(Name, LfsUIPlayerPlaceholder) then
    begin
      Value := FPlayerName;
      Result := true;
    end
  else
    begin
      if Assigned(FProject.FHook) then FProject.FHook.Placeholder(Self, Name, Value, Result);
      if not Result and Assigned(FProject.FOnPlaceholder) then
        FProject.FOnPlaceholder(FProject, Self, Name, Value, Result);
    end;
end;

function TLfsUISession.Showing(const Name: string): boolean;
var
  Screen: TLfsUIScreen;
begin
  Screen := FProject.Screens.Find(Name);
  Result := Assigned(Screen) and ((FOverlays.IndexOf(Screen) >= 0) or (Menu = Screen));
end;

function TLfsUISession.Button(ClickID: Byte): TLfsButton;
begin
  if ClickID <= CLICKID_MAX then Result := FButtons[ClickID] else Result := nil;
end;

function TLfsUISession.ScreenOf(ClickID: Byte): TLfsUIScreen;
begin
  if ClickID <= CLICKID_MAX then Result := FScreenOf[ClickID] else Result := nil;
end;

// Raises for a ClickID two of the screens would show
procedure TLfsUISession.CheckTogether(Menu: TLfsUIScreen; Overlays: TList);
var
  Owners: array[0..CLICKID_MAX] of TLfsUIScreen;
  Elements: TList;

  procedure Take(Screen: TLfsUIScreen);
  var
    i: Integer;
    ClickID: Byte;
  begin
    if Screen = nil then exit;
    Elements.Clear;
    Screen.Source.GetElements(Elements);
    for i := 0 to Elements.Count - 1 do
      begin
        ClickID := TLfsUIElement(Elements[i]).ClickID;
        if Assigned(Owners[ClickID]) and (Owners[ClickID] <> Screen) then
          raise ELfsUIProject.CreateFmt('Screens %s and %s both have button %d: screens ' +
            'shown together need ClickIDs of their own', [Owners[ClickID].DisplayName,
            Screen.DisplayName, ClickID]);
        Owners[ClickID] := Screen;
      end;
  end;

var
  i: Integer;
begin
  FillChar(Owners, SizeOf(Owners), 0);
  Elements := TList.Create;
  try
    for i := 0 to Overlays.Count - 1 do
      Take(Overlays[i]);
    Take(Menu);
  finally
    Elements.Free;
  end;
end;

procedure TLfsUISession.ScreenChanged(Screen: TLfsUIScreen; Shown: boolean);
begin
  if Screen = nil then exit;
  if Assigned(FProject.FHook) then FProject.FHook.ScreenShown(Self, Screen, Shown);
  if Shown then
    begin
      if Assigned(FProject.FOnShow) then FProject.FOnShow(FProject, Self, Screen);
    end
  else if Assigned(FProject.FOnHide) then
    FProject.FOnHide(FProject, Self, Screen);
end;

procedure TLfsUISession.Show(const Name: string);
var
  Screen: TLfsUIScreen;
begin
  Screen := FProject.Screens.Find(Name);
  if Screen = nil then raise ELfsUIProject.CreateFmt('There is no screen %s', [Name]);
  Show(Screen);
end;

procedure TLfsUISession.Show(Screen: TLfsUIScreen);
var
  Old: TLfsUIScreen;
  Overlays: TList;
  i: Integer;
begin
  FProject.Check(Screen);
  BeginUpdate;
  try
    if Screen.Kind = skOverlay then
      begin
        if FOverlays.IndexOf(Screen) >= 0 then exit;
        Overlays := TList.Create;
        try
          Overlays.Assign(FOverlays);
          Overlays.Add(Screen);
          CheckTogether(Menu, Overlays);
        finally
          Overlays.Free;
        end;
        FOverlays.Add(Screen);
        Update;
        ScreenChanged(Screen, true);
      end
    else
      begin
        Old := Menu;
        if Old = Screen then exit;
        CheckTogether(Screen, FOverlays);
        // A menu shown before comes back, those over it go
        i := FMenus.IndexOf(Screen);
        if i >= 0 then FMenus.Count := i;
        FMenus.Add(Screen);
        Update;
        ScreenChanged(Old, false);
        ScreenChanged(Screen, true);
      end;
  finally
    EndUpdate;
  end;
end;

procedure TLfsUISession.Hide(const Name: string);
var
  Screen: TLfsUIScreen;
begin
  Screen := FProject.Screens.Find(Name);
  if Assigned(Screen) then Hide(Screen);
end;

procedure TLfsUISession.Hide(Screen: TLfsUIScreen);
var
  Old: TLfsUIScreen;
  i: Integer;
begin
  BeginUpdate;
  try
    if FOverlays.Remove(Screen) >= 0 then
      begin
        Update;
        ScreenChanged(Screen, false);
      end
    else
      begin
        i := FMenus.IndexOf(Screen);
        if i < 0 then exit;
        Old := Menu;
        FMenus.Count := i;
        Update;
        ScreenChanged(Old, false);
        ScreenChanged(Menu, true);
      end;
  finally
    EndUpdate;
  end;
end;

procedure TLfsUISession.Back;
begin
  if Assigned(Menu) then Hide(Menu);
end;

procedure TLfsUISession.Close;
var
  Old: TLfsUIScreen;
begin
  Old := Menu;
  if Old = nil then exit;
  BeginUpdate;
  try
    FMenus.Clear;
    Update;
    ScreenChanged(Old, false);
  finally
    EndUpdate;
  end;
end;

// A screen removed from the component
procedure TLfsUISession.Forget(Screen: TLfsUIScreen);
var
  i: Integer;
begin
  FOverlays.Remove(Screen);
  for i := FMenus.Count - 1 downto 0 do
    if FMenus[i] = Screen then FMenus.Delete(i);
  for i := 0 to CLICKID_MAX do
    if FScreenOf[i] = Screen then FScreenOf[i] := nil;
  Update;
end;

procedure TLfsUISession.BeginUpdate;
begin
  Inc(FUpdateCount);
end;

procedure TLfsUISession.EndUpdate;
begin
  Dec(FUpdateCount);
  if (FUpdateCount = 0) and FPending then Update;
end;

procedure TLfsUISession.Update;
begin
  if FUpdateCount > 0 then
    begin
      FPending := true;
      exit;
    end;
  FPending := false;
  if FHidden or not FProject.Active then exit;
  Render;
end;

procedure TLfsUISession.Refresh;
begin
  FShown.Clear;
  Update;
end;

// The buttons of the overlays and the menu, their texts filled in, sent as they changed
procedure TLfsUISession.Render;
var
  Shown: TList;
  Buttons: TList;
  Elements: TList;
  ScreenOf: array[0..CLICKID_MAX] of TLfsUIScreen;
  i, j: Integer;
  Screen: TLfsUIScreen;
  Element: TLfsUIElement;
  Button: TLfsButton;
begin
  FillChar(ScreenOf, SizeOf(ScreenOf), 0);
  Shown := TList.Create;
  Buttons := TList.Create;
  Elements := TList.Create;
  try
    Shown.Assign(FOverlays);
    if Assigned(Menu) then Shown.Add(Menu);
    try
      for i := 0 to Shown.Count - 1 do
        begin
          Screen := Shown[i];
          Elements.Clear;
          Screen.Source.GetElements(Elements);
          for j := 0 to Elements.Count - 1 do
            begin
              Element := Elements[j];
              Button := TLfsButton.Create(false);
              Buttons.Add(Button);
              Button.Assign(Element);
              if Screen.Kind = skOverlay then FProject.MoveOverlay(Button);
              Button.Text := LfsExpandPlaceholders(Element.Text, FValues, Lookup);
              Button.Caption := LfsExpandPlaceholders(Element.Caption, FValues, Lookup);
              ScreenOf[Button.ClickID] := Screen;
            end;
        end;
      FShown.Show(FProject.LfsUI, FUCID, Buttons);
    except
      for i := 0 to Buttons.Count - 1 do
        TLfsButton(Buttons[i]).Free;
      raise;
    end;
    FreeButtons;
    for i := 0 to Buttons.Count - 1 do
      begin
        Button := Buttons[i];
        FButtons[Button.ClickID] := Button;
      end;
    Move(ScreenOf, FScreenOf, SizeOf(ScreenOf));
  finally
    Elements.Free;
    Buttons.Free;
    Shown.Free;
  end;
end;

procedure TLfsUIProject.SetOverlayMove(const Value: string);
var
  X, Y: Integer;
begin
  X := 0;
  Y := 0;
  if Value <> '' then
    begin
      X := StrToIntDef(Trim(Copy(Value, 1, Pos(',', Value) - 1)), MaxInt);
      Y := StrToIntDef(Trim(Copy(Value, Pos(',', Value) + 1, MaxInt)), MaxInt);
      if (Abs(X) > LfsUIScreenUnits) or (Abs(Y) > LfsUIScreenUnits) then
        raise ELfsUIProject.CreateFmt('The overlays are moved as 0,8 (to the right, down), at most %d, not "%s"',
          [LfsUIScreenUnits, Value]);
    end;
  FOverlayMove := Value;
  FMoveX := X;
  FMoveY := Y;
  Refresh;
end;

procedure TLfsUIProject.MoveOverlay(Button: TLfsButton);

  // Up to the screen's edge
  function Moved(At, Size, Way: Integer): Byte;
  begin
    if Way = 0 then Result := At else Result := EnsureRange(At + Way, 0, LfsUIScreenUnits - Size);
  end;

begin
  Button.Left := Moved(Button.Left, Button.Width, FMoveX);
  Button.Top := Moved(Button.Top, Button.Height, FMoveY);
end;

function TLfsUIProject.StartOverlays: TLfsRects;
var
  Elements: TList;
  Button: TLfsButton;
  i, j: Integer;
begin
  Result := nil;
  Elements := TList.Create;
  Button := TLfsButton.Create(false);
  try
    for i := 0 to FScreens.Count - 1 do
      if FScreens[i].AutoShow and (FScreens[i].Kind = skOverlay) then FScreens[i].Source.GetElements(Elements);
    for j := 0 to Elements.Count - 1 do
      begin
        Button.Assign(TLfsUIElement(Elements[j]));
        MoveOverlay(Button);
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := Bounds(Button.Left, Button.Top, Button.Width, Button.Height);
      end;
  finally
    Button.Free;
    Elements.Free;
  end;
end;

// A line that starts with the prefix of the commands, #0 for none
function HasPrefix(const Text: string; Prefix: Char): boolean;
begin
  Result := (Prefix <> #0) and (Copy(Text, 1, 1) = Prefix);
end;

function LfsUITypedCommand(const Packet; Prefix: Char): string;
begin
  Result := '';
  if TByteArray(Packet)[1] = ISP_III then
    begin
      Result := Trim(LfsStr(IS_III(Packet).Msg));
      // /i !name is meant as /i name
      if HasPrefix(Result, Prefix) then Delete(Result, 1, 1);
    end
  else if (TByteArray(Packet)[1] = ISP_MSO) and (IS_MSO(Packet).UserType in [MSO_USER, MSO_PREFIX]) then
    begin
      Result := LfsChatText(IS_MSO(Packet));
      if HasPrefix(Result, Prefix) then Result := Trim(Copy(Result, 2, MaxInt)) else Result := '';
    end;
end;

function LfsUITypedHere(const Packet): boolean;
begin
  Result := (TByteArray(Packet)[1] = ISP_III) or (IS_MSO(Packet).UserType = MSO_PREFIX);
end;

function LfsChatText(const Packet: IS_MSO): string;
var
  Line, Name: WideString;
begin
  Result := LfsStr(Packet.Msg);
  Line := LfsTextToWide(Result);
  Name := LfsTextToWide(Copy(Result, 1, Packet.TextStart));
  Result := LfsWideToText(Copy(Line, Length(Name) + 1, MaxInt));
end;

{ TLfsUIDebugMarks }

constructor TLfsUIDebugMarks.Create;
begin
  inherited;
  FBreakpoints := TCollection.Create(TLfsUIBreakpoint);
  FWatches := TStringList.Create;
end;

destructor TLfsUIDebugMarks.Destroy;
begin
  FBreakpoints.Free;
  FWatches.Free;
  inherited;
end;

function TLfsUIDebugMarks.GetBreakpoint(Index: Integer): TLfsUIBreakpoint;
begin
  Result := TLfsUIBreakpoint(FBreakpoints.Items[Index]);
end;

function TLfsUIDebugMarks.GetCount: Integer;
begin
  Result := FBreakpoints.Count;
end;

function TLfsUIDebugMarks.GetWatches: TStrings;
begin
  Result := FWatches;
end;

procedure TLfsUIDebugMarks.Clear;
begin
  ClearBreakpoints;
  FWatches.Clear;
end;

procedure TLfsUIDebugMarks.ClearBreakpoints;
begin
  FBreakpoints.Clear;
end;

procedure TLfsUIDebugMarks.AddBreakpoint(Line: Integer; Enabled: boolean; const Condition: string);
var
  Added: TLfsUIBreakpoint;
begin
  Added := TLfsUIBreakpoint(FBreakpoints.Add);
  Added.Line := Line;
  Added.Enabled := Enabled;
  Added.Condition := Condition;
end;

procedure TLfsUIDebugMarks.Read(Node: IXMLNode);
var
  i: Integer;
  Child: IXMLNode;
begin
  for i := 0 to Node.ChildNodes.Count - 1 do
    begin
      Child := Node.ChildNodes[i];
      if Child.NodeName = BreakpointTag then
        AddBreakpoint(StrToIntDef(LfsAttr(Child, 'line'), 0), LfsAttrBool(Child, 'enabled', true),
          LfsAttr(Child, 'condition'))
      else if Child.NodeName = WatchTag then
        FWatches.Add(LfsAttr(Child, 'expression'));
    end;
end;

// Nothing for no breakpoint and no watch
procedure TLfsUIDebugMarks.Write(Parent: IXMLNode; const Tag: string);
var
  i: Integer;
  Node, Child: IXMLNode;
begin
  if (BreakpointCount = 0) and (FWatches.Count = 0) then exit;
  Node := Parent.AddChild(Tag);
  for i := 0 to BreakpointCount - 1 do
    with Breakpoints[i] do
      begin
        Child := Node.AddChild(BreakpointTag);
        Child.Attributes['line'] := IntToStr(Line);
        if not Enabled then Child.Attributes['enabled'] := '0';
        if Condition <> '' then Child.Attributes['condition'] := Condition;
      end;
  for i := 0 to FWatches.Count - 1 do
    Node.AddChild(WatchTag).Attributes['expression'] := FWatches[i];
end;

{ TLfsUIProject }

constructor TLfsUIProject.Create(AOwner: TComponent);
begin
  inherited;
  FScreens := TLfsUIScreenItems.Create(Self, TLfsUIScreen);
  FSessions := TList.Create;
  FValues := TStringList.Create;
  FValues.OnChange := ValuesChange;
  FScript := TStringList.Create;
  FTest := TStringList.Create;
  FScriptMarks := TLfsUIDebugMarks.Create;
  FTestMarks := TLfsUIDebugMarks.Create;
end;

destructor TLfsUIProject.Destroy;
var
  i: Integer;
begin
  if Assigned(FSessions) then
    for i := 0 to FSessions.Count - 1 do
      TLfsUISession(FSessions[i]).Free;
  FreeAndNil(FSessions);
  FreeAndNil(FScreens);
  FValues.Free;
  FScript.Free;
  FTest.Free;
  FScriptMarks.Free;
  FTestMarks.Free;
  inherited;
end;

procedure TLfsUIProject.SetScript(const Value: TStrings);
begin
  FScript.Assign(Value);
end;

procedure TLfsUIProject.SetTest(const Value: TStrings);
begin
  FTest.Assign(Value);
end;

procedure TLfsUIProject.SetScreens(const Value: TLfsUIScreenItems);
begin
  FScreens.Assign(Value);
end;

function TLfsUIProject.GetValues: TStrings;
begin
  Result := FValues;
end;

procedure TLfsUIProject.SetValues(const Value: TStrings);
begin
  FValues.Assign(Value);
end;

function TLfsUIProject.GetValue(const Name: string): string;
begin
  Result := ListValue(FValues, Name);
end;

procedure TLfsUIProject.SetValue(const Name, Value: string);
begin
  SetListValue(FValues, Name, Value);
end;

procedure TLfsUIProject.ValuesChange(Sender: TObject);
begin
  if Assigned(FSessions) then Update;
end;

function TLfsUIProject.GetSession(Index: Integer): TLfsUISession;
begin
  Result := FSessions[Index];
end;

function TLfsUIProject.GetSessionCount: Integer;
begin
  Result := FSessions.Count;
end;

procedure TLfsUIProject.SetLfsUI(const Value: TLfsUI);
begin
  if Value = FLfsUI then exit;
  LfsRelink(Self, TComponent(FLfsUI), Value);
  LinkInSim;
end;

procedure TLfsUIProject.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  if AComponent = FHook then FHook := nil;
  if AComponent = FLfsUI then
    begin
      FLfsUI := nil;
      LinkInSim;
    end;
end;

procedure TLfsUIProject.Loaded;
begin
  inherited;
  LoadProject;
  LinkInSim;
end;

// The link follows the InSim of LfsUI (at run time)
procedure TLfsUIProject.LinkInSim;
begin
  TLfsUILink.Follow(FLink, Self, FLfsUI, PacketReceived);
end;

function TLfsUIProject.Active: boolean;
begin
  LinkInSim;
  Result := Assigned(FLfsUI) and FLfsUI.Connected;
end;

function TLfsUIProject.Local: boolean;
begin
  Result := Assigned(FLfsUI) and Assigned(FLfsUI.InSim) and (AF_ISF_LOCAL in FLfsUI.InSim.Flags);
end;

function TLfsUIProject.Reaches(UCID: Byte): boolean;
begin
  Result := (UCID < 255) and (not Local or (UCID = 0));
end;

function TLfsUIProject.CommandPrefix: Char;
begin
  if Assigned(FLfsUI) and Assigned(FLfsUI.InSim) then Result := Char(FLfsUI.InSim.Prefix) else Result := #0;
end;

function TLfsUIProject.IsCommandLine(const Text: string): boolean;
begin
  Result := HasPrefix(Text, CommandPrefix);
end;

function TLfsUIProject.ConnectionName(UCID: Byte): string;
begin
  Result := FPlayerNames[UCID];
end;

function TLfsUIProject.CommandText(const Command: string): string;
begin
  if CommandPrefix <> #0 then Result := CommandPrefix + Command else Result := '/i ' + Command;
end;

// The session of what a connection typed: with AF_ISF_LOCAL only this computer's (0), which
// the host may name by its own id of the connection; -1 for none
function TLfsUIProject.SessionUCID(UCID: Byte): Integer;
begin
  if not Local then
    begin
      if UCID < 255 then Result := UCID else Result := -1;
    end
  else if UCID = FLocalUCID then
    Result := 0
  else
    Result := -1;
end;

function TLfsUIProject.Find(UCID: Byte): TLfsUISession;
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    begin
      Result := FSessions[i];
      if Result.UCID = UCID then exit;
    end;
  Result := nil;
end;

function TLfsUIProject.Session(UCID: Byte): TLfsUISession;
var
  i: Integer;
begin
  Result := Find(UCID);
  if Assigned(Result) then exit;
  if UCID = 255 then raise ELfsUIProject.Create('There is no session of connection 255 (all)');
  Result := TLfsUISession.Create(Self, UCID);
  Result.TakeNames;
  FSessions.Add(Result);
  Result.BeginUpdate;
  try
    if Assigned(FHook) then FHook.SessionStart(Result);
    if Assigned(FOnSessionStart) then FOnSessionStart(Self, Result);
    for i := 0 to FScreens.Count - 1 do
      if FScreens[i].AutoShow then Result.Show(FScreens[i]);
  finally
    Result.EndUpdate;
  end;
end;

procedure TLfsUIProject.EndSession(Session: TLfsUISession);
begin
  FSessions.Remove(Session);
  try
    if not (csDestroying in ComponentState) then
      begin
        if Assigned(FHook) then FHook.SessionEnd(Session);
        if Assigned(FOnSessionEnd) then FOnSessionEnd(Self, Session);
      end;
  finally
    Session.Free;
  end;
end;

procedure TLfsUIProject.Show(UCID: Byte; const Name: string);
var
  i: Integer;
begin
  if UCID <> 255 then
    Session(UCID).Show(Name)
  else
    for i := 0 to FSessions.Count - 1 do
      TLfsUISession(FSessions[i]).Show(Name);
end;

procedure TLfsUIProject.Hide(UCID: Byte; const Name: string);
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    if (UCID = 255) or (TLfsUISession(FSessions[i]).UCID = UCID) then
      TLfsUISession(FSessions[i]).Hide(Name);
end;

procedure TLfsUIProject.Close(UCID: Byte);
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    if (UCID = 255) or (TLfsUISession(FSessions[i]).UCID = UCID) then
      TLfsUISession(FSessions[i]).Close;
end;

procedure TLfsUIProject.Refresh;
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    TLfsUISession(FSessions[i]).Refresh;
end;

procedure TLfsUIProject.Update;
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    TLfsUISession(FSessions[i]).Update;
end;

{ Projects }

procedure TLfsUIProject.SetProjectFile(const Value: string);
begin
  if Value = FProjectFile then exit;
  FProjectFile := Value;
  LoadProject;
end;

// The project file at run time, once the form is read
procedure TLfsUIProject.LoadProject;
begin
  if (FProjectFile = '') or ([csDesigning, csLoading] * ComponentState <> []) then exit;
  LoadFromFile(LfsProgramFile(FProjectFile));
end;

procedure TLfsUIProject.LoadFromFile(const FileName: string);
begin
  LoadCopy(FileName, ExpandFileName(FileName));
end;

procedure TLfsUIProject.LoadCopy(const FileName, OfFile: string);
var
  Doc: IXMLDocument;
begin
  Doc := LfsNewXMLDocument;
  Doc.LoadFromFile(FileName);
  Doc.Active := true;
  ReadDocument(Doc, FileName, OfFile);
end;

procedure TLfsUIProject.LoadFromXML(const Xml: string);
var
  Doc: IXMLDocument;
begin
  Doc := LfsNewXMLDocument;
  Doc.LoadFromXML(Xml);
  Doc.Active := true;
  ReadDocument(Doc, 'The text', '');
end;

// The screens, values, script, test and debugger's marks of a project document (Source names it in the error when it is
// no project), and
// NewFileName its FileName from then on
procedure TLfsUIProject.ReadDocument(Doc: IXMLDocument; const Source, NewFileName: string);

  // The text of a node, in a CDATA section or as text
  function NodeText(const Node: IXMLNode): string;
  var
    i: Integer;
  begin
    Result := '';
    for i := 0 to Node.ChildNodes.Count - 1 do
      if Node.ChildNodes[i].NodeType in [ntText, ntCData] then
        Result := Result + VarToStr(Node.ChildNodes[i].NodeValue);
  end;

var
  Root, Node, Marks: IXMLNode;
  i, j: Integer;
  Screen: TLfsUIScreen;
begin
  Root := ProjectRoot(Doc);
  if Root = nil then raise ELfsUIProject.CreateFmt('%s is not a project', [Source]);
  FValues.BeginUpdate;
  FScreens.BeginUpdate;
  try
    Clear;
    FFileName := NewFileName;
    for i := 0 to Root.ChildNodes.Count - 1 do
      begin
        Node := Root.ChildNodes[i];
        if Node.NodeName = ValueTag then
          FValues.Add(LfsAttr(Node, 'name') + '=' + LfsAttr(Node, 'value'))
        else if Node.NodeName = ScriptTag then
          FScript.Text := NodeText(Node)
        else if Node.NodeName = TestTag then
          FTest.Text := NodeText(Node)
        else if Node.NodeName = DebugTag then
          for j := 0 to Node.ChildNodes.Count - 1 do
            begin
              Marks := Node.ChildNodes[j];
              if Marks.NodeName = ScriptTag then FScriptMarks.Read(Marks)
              else if Marks.NodeName = TestTag then FTestMarks.Read(Marks);
            end
        else if Node.NodeName = ScreenTag then
          begin
            Screen := FScreens.Add;
            Screen.Name := LfsAttr(Node, 'name');
            if LfsNameIndex(LfsAttr(Node, 'kind'), LfsUIScreenKindNames) = Ord(skOverlay) then
              Screen.Kind := skOverlay;
            Screen.Command := LfsAttr(Node, 'command');
            Screen.AutoShow := LfsAttrBool(Node, 'autoshow', false);
            Screen.FLoaded := TLfsUILayout.Create(nil);
            Screen.FLoaded.ReadXML(Node);
          end;
      end;
  finally
    FScreens.EndUpdate;
    FValues.EndUpdate;
  end;
end;

procedure TLfsUIProject.Clear;
begin
  Edited := nil;
  FScreens.Clear;
  FValues.Clear;
  FScript.Clear;
  FTest.Clear;
  FScriptMarks.Clear;
  FTestMarks.Clear;
  FFileName := '';
end;

class function TLfsUIProject.IsProjectFile(const FileName: string): boolean;
var
  Doc: IXMLDocument;
begin
  Result := false;
  if not FileExists(FileName) then exit;
  Doc := LfsNewXMLDocument;
  try
    Doc.LoadFromFile(FileName);
    Doc.Active := true;
    Result := ProjectRoot(Doc) <> nil;
  except
    // Not XML: no project
  end;
end;

function TLfsUIProject.WriteDocument: IXMLDocument;
var
  Doc: IXMLDocument;
  Root, Node: IXMLNode;

  // Code in a node of its own, none when it is empty. A CDATA section keeps it readable; text with ']]>' goes as
  // escaped text
  procedure AddCode(const Tag, Code: string);
  begin
    if Trim(Code) = '' then exit;
    if Pos(']]>', Code) = 0 then
      Root.AddChild(Tag).ChildNodes.Add(Doc.CreateNode(Code, ntCData))
    else
      Root.AddChild(Tag).Text := Code;
  end;

var
  i: Integer;
  Screen: TLfsUIScreen;
begin
  Doc := LfsNewXMLDocument;
  Doc.Active := true;
  Root := Doc.AddChild(ProjectTag);
  for i := 0 to FValues.Count - 1 do
    begin
      Node := Root.AddChild(ValueTag);
      Node.Attributes['name'] := FValues.Names[i];
      Node.Attributes['value'] := FValues.ValueFromIndex[i];
    end;
  for i := 0 to FScreens.Count - 1 do
    begin
      Screen := FScreens[i];
      Node := Root.AddChild(ScreenTag);
      Node.Attributes['name'] := Screen.Name;
      Node.Attributes['kind'] := LfsUIScreenKindNames[Screen.Kind];
      if Screen.Command <> '' then Node.Attributes['command'] := Screen.Command;
      if Screen.AutoShow then Node.Attributes['autoshow'] := '1';
      Screen.Source.WriteXML(Node);
    end;
  AddCode(ScriptTag, FScript.Text);
  AddCode(TestTag, FTest.Text);
  Node := Doc.CreateNode(DebugTag);
  FScriptMarks.Write(Node, ScriptTag);
  FTestMarks.Write(Node, TestTag);
  if Node.HasChildNodes then Root.ChildNodes.Add(Node);
  Result := Doc;
end;

function TLfsUIProject.AsXML: WideString;
var
  Bytes: AnsiString;
begin
  Bytes := LfsXMLBytes(WriteDocument);
  Result := LfsUtf8ToWide(PAnsiChar(Bytes), Length(Bytes));
end;

procedure TLfsUIProject.SaveCopy(const FileName: string);
begin
  LfsSaveXMLDocument(WriteDocument, FileName);
end;

procedure TLfsUIProject.SaveToFile(const FileName, Backup: string);
var
  i: Integer;
  Screen: TLfsUIScreen;
begin
  LfsSaveXMLDocument(WriteDocument, FileName, Backup);
  FFileName := ExpandFileName(FileName);
  for i := 0 to FScreens.Count - 1 do
    begin
      Screen := FScreens[i];
      Screen.FileName := '';
      Screen.Source.MarkSaved;
    end;
end;

procedure TLfsUIProject.SetEdited(const Value: TLfsUIScreen);
begin
  if Value = FEdited then exit;
  FEdited := Value;
  LayoutChanged;
end;

function TLfsUIProject.GetLayout: TLfsUILayout;
begin
  if Assigned(FEdited) then Result := FEdited.Source else Result := nil;
end;

procedure TLfsUIProject.ScreenGone(Screen: TLfsUIScreen);
var
  i: Integer;
begin
  if Screen = FEdited then Edited := nil;
  if Assigned(FSessions) then
    for i := 0 to FSessions.Count - 1 do
      TLfsUISession(FSessions[i]).Forget(Screen);
end;

{ Placeholders }

type
  // Notes the names LfsExpandPlaceholders finds, replacing none
  TPlaceholderNames = class
    Names: TStrings;
    function Collect(const Name: string; var Value: string): boolean;
  end;

function TPlaceholderNames.Collect(const Name: string; var Value: string): boolean;
begin
  if Name <> '' then Names.Add(Name);
  Result := false;
end;

procedure TLfsUIProject.GetPlaceholders(Names: TStrings);
var
  Found: TStringList;
  Collector: TPlaceholderNames;
  Elements: TList;
  i, j: Integer;
  Element: TLfsUIElement;
begin
  Found := TStringList.Create;
  Collector := TPlaceholderNames.Create;
  Elements := TList.Create;
  try
    Found.Sorted := true;
    Found.Duplicates := dupIgnore;
    Collector.Names := Found;
    for i := 0 to FValues.Count - 1 do
      Found.Add(FValues.Names[i]);
    for i := 0 to FScreens.Count - 1 do
      begin
        FScreens[i].Source.GetElements(Elements);
        for j := 0 to Elements.Count - 1 do
          begin
            Element := Elements[j];
            LfsExpandPlaceholders(Element.Text, nil, Collector.Collect);
            LfsExpandPlaceholders(Element.Caption, nil, Collector.Collect);
          end;
      end;
    Names.Assign(Found);
  finally
    Elements.Free;
    Collector.Free;
    Found.Free;
  end;
end;

procedure TLfsUIProject.GetActionSuggestions(Typed: boolean; Items: TStrings);
var
  Names: TStringList;
  i: Integer;
  Screen: TLfsUIScreen;
begin
  Names := TStringList.Create;
  try
    GetPlaceholders(Names);
    if Typed then
      for i := 0 to Names.Count - 1 do
        Items.Add(ActionSet + ':' + Names[i]);
    for i := 0 to FScreens.Count - 1 do
      begin
        Screen := FScreens[i];
        if Screen.Name = '' then continue;
        Items.Add(ActionGoto + ':' + Screen.Name);
        if Screen.Kind = skOverlay then Items.Add(ActionOverlay + ':' + Screen.Name);
      end;
    Items.Add(ActionBack);
    Items.Add(ActionClose);
    if not Typed then
      for i := 0 to Names.Count - 1 do
        Items.Add(ActionSet + ':' + Names[i] + '=');
  finally
    Names.Free;
  end;
end;

{ Actions }

class function TLfsUIProject.ActionMethod(const Actions: string): string;
var
  List: TStringList;
  i: Integer;
  Verb, Arg: string;
begin
  Result := '';
  List := TStringList.Create;
  try
    SplitActions(Actions, List);
    for i := 0 to List.Count - 1 do
      begin
        ActionParts(List[i], Verb, Arg);
        if Verb <> '' then continue;
        Result := Arg;
        exit;
      end;
  finally
    List.Free;
  end;
end;

// Actions with Name renamed (a function in the same case only), as they were when they do not have it
function RenamedActions(Kind: TLfsUIReference; const Actions, Name, NewName: string): string;
var
  List: TStringList;
  i: Integer;
  Verb, Arg, ValueName, Value: string;
  Found: boolean;
begin
  Result := Actions;
  Found := false;
  List := TStringList.Create;
  try
    SplitActions(Actions, List);
    for i := 0 to List.Count - 1 do
      begin
        ActionParts(List[i], Verb, Arg);
        SetParts(Arg, ValueName, Value);
        case Kind of
          urScreen:
            if ((Verb <> ActionGoto) and (Verb <> ActionOverlay)) or not SameText(Arg, Name) then continue
            else List[i] := Verb + ':' + NewName;
          urValue:
            if (Verb <> ActionSet) or not SameText(ValueName, Name) then continue
            else List[i] := Verb + ':' + NewName + Copy(Arg, Pos('=', Arg + '='), MaxInt);
          urFunction:
            if (Verb <> '') or (Arg <> Name) then continue else List[i] := NewName;
        end;
        Found := true;
      end;
    if not Found then exit;
    Result := '';
    for i := 0 to List.Count - 1 do
      begin
        if i > 0 then Result := Result + ';';
        Result := Result + List[i];
      end;
  finally
    List.Free;
  end;
end;

function TLfsUIProject.RenameReferences(Kind: TLfsUIReference; const Name, NewName: string; Count: boolean): Integer;
var
  Elements: TList;
  i, j, Found: Integer;
  Element: TLfsUIElement;

  // What a text is from now on, New counted when it is another than Old
  function Renamed(const Old, New: string): string;
  begin
    if New <> Old then Inc(Found);
    if Count then Result := Old else Result := New;
  end;

  function RenamedText(const Text: string): string;
  begin
    Result := Text;
    if Kind = urValue then
      Result := StringReplace(Text, '{' + Name + '}', '{' + NewName + '}', [rfReplaceAll, rfIgnoreCase]);
  end;

begin
  Found := 0;
  Elements := TList.Create;
  try
    for i := 0 to FScreens.Count - 1 do
      begin
        Elements.Clear;
        FScreens[i].Source.GetElements(Elements);
        FScreens[i].Source.BeginUpdate;
        try
          for j := 0 to Elements.Count - 1 do
            begin
              Element := Elements[j];
              Element.OnClickName := Renamed(Element.OnClickName,
                RenamedActions(Kind, Element.OnClickName, Name, NewName));
              Element.OnTypeName := Renamed(Element.OnTypeName, RenamedActions(Kind, Element.OnTypeName, Name, NewName));
              Element.Text := Renamed(Element.Text, RenamedText(Element.Text));
              Element.Caption := Renamed(Element.Caption, RenamedText(Element.Caption));
            end;
        finally
          FScreens[i].Source.EndUpdate;
        end;
      end;
  finally
    Elements.Free;
  end;
  Result := Found;
end;

procedure TLfsUIProject.Check(Screen: TLfsUIScreen);
var
  Elements: TList;
  i: Integer;
  Element: TLfsUIElement;
begin
  Elements := TList.Create;
  try
    Screen.Source.GetElements(Elements);
    for i := 0 to Elements.Count - 1 do
      begin
        Element := Elements[i];
        CheckActions(Screen, Element.OnClickName);
        CheckActions(Screen, Element.OnTypeName);
      end;
  finally
    Elements.Free;
  end;
end;

procedure TLfsUIProject.CheckActions(Screen: TLfsUIScreen; const Actions: string);
var
  List: TStringList;
  i: Integer;
  Verb, Arg, Name, Value: string;
  Target: TLfsUIScreen;
begin
  List := TStringList.Create;
  try
    SplitActions(Actions, List);
    for i := 0 to List.Count - 1 do
      begin
        ActionParts(List[i], Verb, Arg);
        if Verb = '' then
          begin
            if not (Assigned(FHook) and FHook.TakesMethods) then
              LfsOwnerMethod(Self, Arg);
          end
        else if (Verb = ActionGoto) or (Verb = ActionOverlay) then
          begin
            Target := FScreens.Find(Arg);
            if Target = nil then
              raise ELfsUIProject.CreateFmt('Screen %s: %s names no screen', [Screen.DisplayName, List[i]]);
            if (Verb = ActionOverlay) and (Target.Kind <> skOverlay) then
              raise ELfsUIProject.CreateFmt('Screen %s: %s is not an overlay', [Screen.DisplayName, Arg]);
          end
        else if Verb = ActionSet then
          begin
            SetParts(Arg, Name, Value);
            if Name = '' then
              raise ELfsUIProject.CreateFmt('Screen %s: %s names no value', [Screen.DisplayName, List[i]]);
          end
        else if (Verb <> ActionBack) and (Verb <> ActionClose) then
          raise ELfsUIProject.CreateFmt('Screen %s: %s is no action', [Screen.DisplayName, List[i]]);
      end;
  finally
    List.Free;
  end;
end;

// In their order; the session sends what they changed once they all ran
procedure TLfsUIProject.RunActions(Session: TLfsUISession; Button: TLfsButton;
  const Actions: string; IsType: boolean; CFlags: Byte; const Text: string);
var
  List: TStringList;
  i: Integer;
  Verb, Arg, Name, Value: string;
  Method: TMethod;
begin
  List := TStringList.Create;
  try
    SplitActions(Actions, List);
    for i := 0 to List.Count - 1 do
      begin
        ActionParts(List[i], Verb, Arg);
        if Verb = '' then
          begin
            if not (Assigned(FHook) and FHook.Method(Session, Button, Arg, CFlags, Text)) then
              begin
                Method := LfsOwnerMethod(Self, Arg);
                if IsType then
                  TLfsButtonTypeEvent(Method)(Button, Session.UCID, Text)
                else
                  TLfsButtonClickEvent(Method)(Button, Session.UCID, CFlags);
              end;
          end
        else if Verb = ActionGoto then
          Session.Show(Arg)
        else if Verb = ActionBack then
          Session.Back
        else if Verb = ActionClose then
          Session.Close
        else if Verb = ActionOverlay then
          begin
            if Session.Showing(Arg) then Session.Hide(Arg) else Session.Show(Arg);
          end
        else if Verb = ActionSet then
          if IsType then
            Session.Value[Arg] := Text
          else
            begin
              SetParts(Arg, Name, Value);
              Session.Value[Name] := Value;
            end;
      end;
  finally
    List.Free;
  end;
end;

{ Packets }

// An error of a layout or an action is the application's (its error dialog), not the socket's:
// the packets after it are still handled
procedure TLfsUIProject.PacketReceived(const Packet);
begin
  try
    HandlePacket(Packet);
  except
    if Assigned(ApplicationHandleException) then ApplicationHandleException(Self) else raise;
  end;
end;

procedure TLfsUIProject.HandlePacket(const Packet);
var
  Session: TLfsUISession;
  OldName: string;
begin
  case TByteArray(Packet)[1] of
    ISP_VER: Connected;
    ISP_NONE: Disconnected;
    ISP_NCN: Joined(IS_NCN(Packet));
    ISP_NCI: FLanguages[IS_NCI(Packet).UCID] := LfsLanguageCode(IS_NCI(Packet).Language);
    ISP_CPR:
      with IS_CPR(Packet) do
        begin
          OldName := FPlayerNames[UCID];
          FPlayerNames[UCID] := LfsStr(PName);
          if not Local then NewNames(UCID) else if UCID = FLocalUCID then NewNames(0);
          // LFS sends it for another number plate too
          if Assigned(FHook) and (OldName <> '') and (OldName <> FPlayerNames[UCID]) then
            FHook.Renamed(SessionUCID(UCID), FPlayerNames[UCID], OldName);
        end;
    // With AF_ISF_LOCAL only this computer's session, which ends with the connection
    ISP_CNL:
      begin
        FUserNames[IS_CNL(Packet).UCID] := '';
        Exclude(FAdmins, IS_CNL(Packet).UCID);
        FPlayerNames[IS_CNL(Packet).UCID] := '';
        FLanguages[IS_CNL(Packet).UCID] := '';
        Session := nil;
        if not Local then Session := Find(IS_CNL(Packet).UCID);
        if Assigned(Session) then EndSession(Session);
      end;
    ISP_BFN:
      begin
        Session := Find(IS_BFN(Packet).UCID);
        if Assigned(Session) then
          case IS_BFN(Packet).SubT of
            BFN_USER_CLEAR:
              begin
                Session.FHidden := true;
                Session.FShown.Clear;
              end;
            BFN_REQUEST:
              begin
                Session.FHidden := false;
                Session.Refresh;
              end;
          end;
      end;
    ISP_BTC: with IS_BTC(Packet) do Pressed(UCID, ClickID, false, CFlags, '');
    ISP_BTT: with IS_BTT(Packet) do Pressed(UCID, ClickID, true, 0, LfsStr(Text));
    ISP_MSO, ISP_III:
      Command(IS_III(Packet).UCID, LfsUITypedCommand(Packet, CommandPrefix), LfsUITypedHere(Packet));
  end;
end;

// The buttons of every session again, the connections asked for (their names, AutoShow)
procedure TLfsUIProject.Connected;
var
  i: Integer;
begin
  if Assigned(FHook) then FHook.ProjectConnected;
  for i := 0 to FSessions.Count - 1 do
    TLfsUISession(FSessions[i]).FHidden := false;
  Refresh;
  if Local then Session(0);
  if Assigned(FLfsUI.InSim) then FLfsUI.InSim.SendTiny(TINY_NCN, 1);
end;

// LFS took the buttons away and the next connection ids mean other people: every session ends,
// this computer's (0) too, so that a connection starts as the first did (the AutoShow screens,
// the sessions started again)
procedure TLfsUIProject.Disconnected;
var
  i: Integer;
begin
  for i := FSessions.Count - 1 downto 0 do
    EndSession(FSessions[i]);
  for i := 0 to 255 do
    begin
      FUserNames[i] := '';
      FPlayerNames[i] := '';
      FLanguages[i] := '';
    end;
  FAdmins := [];
  FLocalUCID := 0;
  if Assigned(FHook) then FHook.ProjectDisconnected;
end;

// With AF_ISF_LOCAL the names are kept for every connection, session 0 taking those of this
// computer's: the connection LFS calls not remote. On the host's computer that is the host (0) too, so it counts
// only while there is no other
procedure TLfsUIProject.Joined(const Packet: IS_NCN);
var
  UCID: Byte;
  Mine: boolean;
begin
  UCID := Packet.UCID;
  FUserNames[UCID] := LfsStr(Packet.UName);
  if Packet.Admin <> 0 then Include(FAdmins, UCID) else Exclude(FAdmins, UCID);
  FPlayerNames[UCID] := LfsStr(Packet.PName);
  if Local then
    begin
      if UCID = 0 then
        Mine := (FLocalUCID = 0) and (Packet.Flags and NCN_REMOTE = 0)
      else
        Mine := (UCID = FLocalUCID) or (Packet.Flags and NCN_REMOTE = 0);
      if Mine then SetLocalUCID(UCID);
      exit;
    end;
  if Reaches(UCID) and not NewNames(UCID) then Session(UCID);
end;

// The session shows the names its connection has now; false without one
function TLfsUIProject.NewNames(UCID: Byte): boolean;
var
  Session: TLfsUISession;
begin
  Session := Find(UCID);
  Result := Assigned(Session);
  if not Result then exit;
  Session.TakeNames;
  Session.Update;
end;

// A button of a session clicked (IsType false, CFlags) or its text typed (Text): the actions of
// its element, then OnClick or OnType
procedure TLfsUIProject.Pressed(UCID, ClickID: Byte; IsType: boolean; CFlags: Byte;
  const Text: string);
var
  Session: TLfsUISession;
  Button: TLfsButton;
  Screen: TLfsUIScreen;
  Element: TLfsUIElement;
  Actions: string;
begin
  Session := Find(UCID);
  if Session = nil then exit;
  Button := Session.Button(ClickID);
  Screen := Session.ScreenOf(ClickID);
  if (Button = nil) or (Screen = nil) then exit;
  Element := Screen.Source.Find(ClickID);
  Session.BeginUpdate;
  try
    if Assigned(Element) then
      begin
        if IsType then Actions := Element.OnTypeName else Actions := Element.OnClickName;
        RunActions(Session, Button, Actions, IsType, CFlags, Text);
      end;
    if Assigned(FHook) then FHook.Pressed(Session, Button, IsType, CFlags, Text);
    if not IsType and Assigned(FOnClick) then FOnClick(Self, Session, Button, CFlags);
    if IsType and Assigned(FOnType) then FOnType(Self, Session, Button, Text);
  finally
    Session.EndUpdate;
  end;
end;
// A command and what follows it; a screen with that Command shows unless OnCommand handled it
// This computer's connection on the host: session 0 takes its names
procedure TLfsUIProject.SetLocalUCID(UCID: Byte);
begin
  FLocalUCID := UCID;
  Session(0);
  NewNames(0);
end;

// LFS gives a /i command to the InSim programs of the computer it was typed on, and a prefix line
// stays on it: with AF_ISF_LOCAL they are this computer's whatever connection they name (which
// tells it its connection); a chat line counts when it is this computer's connection's
procedure TLfsUIProject.Command(UCID: Byte; const Text: string; Here: boolean);
var
  Name, Params: string;
  i: Integer;
  Handled: boolean;
  Session: TLfsUISession;
  Screen: TLfsUIScreen;
begin
  if Text = '' then exit;
  if Here and Local then
    begin
      if (UCID <> 0) and (UCID <> FLocalUCID) then SetLocalUCID(UCID);
      i := 0;
    end
  else
    i := SessionUCID(UCID);
  if i < 0 then exit;
  UCID := i;
  Name := Text;
  i := Pos(' ', Name);
  if i > 0 then
    begin
      Params := Trim(Copy(Name, i + 1, MaxInt));
      Name := Copy(Name, 1, i - 1);
    end
  else
    Params := '';
  if Name = '' then exit;
  Screen := FScreens.FindCommand(Name);
  if (Screen = nil) and not Assigned(FOnCommand) and (FHook = nil) then exit;
  Session := Self.Session(UCID);
  Handled := false;
  if Assigned(FHook) then FHook.Command(Session, Name, Params, Handled);
  if Assigned(FOnCommand) then FOnCommand(Self, Session, Name, Params, Handled);
  if not Handled and Assigned(Screen) then Session.Show(Screen);
end;

{ TLfsUIProjectHook }

destructor TLfsUIProjectHook.Destroy;
begin
  Project := nil;
  inherited;
end;

// The project's one hook: one linked before lets go of them
procedure TLfsUIProjectHook.SetProject(const Value: TLfsUIProject);
begin
  if Value = FProject then exit;
  if Assigned(FProject) then
    begin
      FProject.FHook := nil;
      FProject.RemoveFreeNotification(Self);
    end;
  if Assigned(Value) and Assigned(Value.FHook) then Value.FHook.Project := nil;
  FProject := Value;
  if Assigned(FProject) then
    begin
      FProject.FHook := Self;
      FProject.FreeNotification(Self);
      FreeNotification(FProject);
    end;
end;

procedure TLfsUIProjectHook.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FProject) then FProject := nil;
end;

procedure TLfsUIProjectHook.ProjectConnected;
begin
end;

procedure TLfsUIProjectHook.ProjectDisconnected;
begin
end;

procedure TLfsUIProjectHook.SessionStart(Session: TLfsUISession);
begin
end;

procedure TLfsUIProjectHook.SessionEnd(Session: TLfsUISession);
begin
end;

procedure TLfsUIProjectHook.Renamed(UCID: Integer; const Name, OldName: string);
begin
end;

procedure TLfsUIProjectHook.ScreenShown(Session: TLfsUISession; Screen: TLfsUIScreen; Shown: boolean);
begin
end;

procedure TLfsUIProjectHook.Pressed(Session: TLfsUISession; Button: TLfsButton; IsType: boolean;
  CFlags: Byte; const Text: string);
begin
end;

procedure TLfsUIProjectHook.Command(Session: TLfsUISession; const Command, Params: string;
  var Handled: boolean);
begin
end;

procedure TLfsUIProjectHook.Placeholder(Session: TLfsUISession; const Name: string;
  var Value: string; var Found: boolean);
begin
end;

function TLfsUIProjectHook.TakesMethods: boolean;
begin
  Result := false;
end;

function TLfsUIProjectHook.Method(Session: TLfsUISession; Button: TLfsButton; const Name: string;
  CFlags: Byte; const Text: string): boolean;
begin
  Result := false;
end;

end.
