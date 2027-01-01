{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIProject;

{$INCLUDE .\LfsDefines.inc}

// In-game screens made of button layouts (.lfsui files of LfsUI Studio), with the script that drives them and its test. A
// TLfsUIProjectRunner shows them (LfsUISessions, LfsUIProjectRunner); here is what they are, no more.
// - A screen is a menu, one at a time on a player's screen, or an overlay (a HUD), which stays on with whichever menu.
// - onclick and ontype of an element name actions, several separated by ';': goto:Name (shows
//   a screen), back, close (every menu), overlay:Name (an overlay on or off), set:name=value
//   (onclick) or set:name (ontype: the text typed), and functions of the script.
// - A project (.lfsproj, LoadFromFile / SaveToFile, FileName) holds the screens, each
//   with its own layout, the values of every session, the script, its test, and the breakpoints and watches of both
//   in one file.
// - Projects that belong together are in a TLfsUIProjectGroup, which a list of them (.lfsgroup) keeps. What runs
//   projects takes an ILfsUIRunnable: a group, or one project. It follows them (ILfsUIProjectsFollower): one that
//   comes, goes, is switched on or off or takes another place is told before and after.

interface

uses
  SysUtils, Classes, XMLIntf, LfsTypes, LfsUI, LfsUILayout;

type
  ELfsUIProject = class(Exception);

  TLfsUIScreenKind = (skMenu, skOverlay);

  // What the actions and texts of the elements name: a screen (goto:, overlay:), a value (set:, {name}), a function
  TLfsUIReference = (urScreen, urValue, urFunction);

  TLfsUIProject = class;
  TLfsUIProjectGroup = class;

  // What becomes of a project among those that run: it is there, goes, has another file, is on or off, has another place
  // among them, or its HUDs have on the screen. Told once, after it: a value or a layout is another, a screen is gone
  TLfsUIProjectChange = (pcAdded, pcRemoved, pcFile, pcEnabled, pcPlace, pcHuds, pcShown, pcScreens);

  // Told of each change twice: before it (Done false), Value being what it will have, and after it, whatever went wrong
  ILfsUIProjectsFollower = interface
    ['{2B7F1C6A-0E0C-4B0E-8C1B-54D9C3E5A7F1}']
    procedure ProjectChange(Project: TLfsUIProject; Change: TLfsUIProjectChange; const Value: string; Done: boolean);
  end;

  // Projects to run, in their order: a group's, or one alone. Those that are off are among them
  ILfsUIRunnable = interface
    ['{9C5D0A3E-7B1F-4F52-A6B4-1D6E2F8C9B30}']
    function ProjectCount: Integer;
    function ProjectAt(Index: Integer): TLfsUIProject;
    procedure Follow(const Follower: ILfsUIProjectsFollower);
    procedure Unfollow(const Follower: ILfsUIProjectsFollower);
  end;

  // A test to run: a script (TLfsUIProjectTester), for Project
  TLfsUITest = record
    Name: string;
    Source: string; // '' for none
    Folder: string; // of what it includes and reads, '' for none
    Project: TLfsUIProject;
  end;

  // Tests to run, in their order: a project's, those of a group's projects, one in a file of its own. An exception for one
  // that cannot be read
  ILfsUITestable = interface
    ['{D8C1F6B2-3E57-4B7E-9A0D-6F4E1C2B5A93}']
    function TestCount: Integer;
    function TestAt(Index: Integer): TLfsUITest;
  end;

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

  // An element that names a screen, a value or a function (TLfsUIProject.GetReferences), and its text or handler that does
  TLfsUIPlace = record
    Screen: TLfsUIScreen;
    Element: TLfsUIElement;
    Text: string;
  end;
  TLfsUIPlaces = array of TLfsUIPlace;

  TLfsUIProject = class(TLfsUILayoutSource, ILfsUIRunnable, ILfsUITestable)
  private
    FFollowers: TInterfaceList;
    FGroup: TLfsUIProjectGroup;
    FEnabled: boolean;
    FScreens: TLfsUIScreenItems;
    FEdited: TLfsUIScreen;
    FValues, FAbout: TStringList;
    FScript, FTest: TStrings;
    FScriptMarks, FTestMarks: TLfsUIDebugMarks;
    FFileName: string;
    FReadAtRun: boolean;
    FOverlayMove: string;
    FMoveX, FMoveY: Integer; // of FOverlayMove
    procedure Changing(Change: TLfsUIProjectChange; const Value: string = ''; Done: boolean = false);
    procedure FollowReferences(Kind: TLfsUIReference; const Name, NewName: string; Change: boolean;
      out Places: TLfsUIPlaces);
    procedure SetGroup(const Value: TLfsUIProjectGroup);
    procedure SetEnabled(const Value: boolean);
    function GetIndex: Integer;
    procedure SetIndex(const Value: Integer);
    procedure SetOverlayMove(const Value: string);
    procedure SetScreens(const Value: TLfsUIScreenItems);
    procedure SetValues(const Value: TStrings);
    function GetValues: TStrings;
    function GetAbout: TStrings;
    procedure SetScript(const Value: TStrings);
    procedure SetTest(const Value: TStrings);
    function GetValue(const Name: string): string;
    procedure SetValue(const Name, Value: string);
    procedure TakeFile(const Value: string);
    procedure SetFileName(const Value: string);
    procedure SetEdited(const Value: TLfsUIScreen);
    procedure LoadProject;
    procedure ValuesChange(Sender: TObject);
    procedure CheckActions(Screen: TLfsUIScreen; const Actions: string);
    procedure ReadDocument(Doc: IXMLDocument; const Source, NewFileName: string);
    function WriteDocument: IXMLDocument;
  protected
    procedure Loaded; override;
    function GetLayout: TLfsUILayout; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // It alone, as projects to run
    function ProjectCount: Integer;
    function ProjectAt(Index: Integer): TLfsUIProject;
    procedure Follow(const Follower: ILfsUIProjectsFollower);
    procedure Unfollow(const Follower: ILfsUIProjectsFollower);
    // Its Test, as a test to run
    function TestCount: Integer;
    function TestAt(Index: Integer): TLfsUITest;
    // Its file with the folder, read yet or not; '' for none. Title: the file's name alone
    function FullName: string;
    function Title: string;
    // As a list of projects has it (TLfsUIProjectGroup.AddLine), with FileName for its file
    function ListLine(const FileName: string): string;
    // Its place in the Group, from 0; -1 without one
    property Index: Integer read GetIndex write SetIndex;
    // The screen edited (a designer of the screens): the views linked by their Project show its
    // layout (Layout), none for nil. A screen removed is no longer edited.
    property Edited: TLfsUIScreen read FEdited write SetEdited;
    // The overlays shown elsewhere than their layouts have them: '0,8', to the right and down in LFS's units (0 to
    // 200), up to the screen's edges; '' for none. For projects that run at once and have their HUDs at the same
    // place. It is not saved
    property OverlayMove: string read FOverlayMove write SetOverlayMove;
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
    // Those texts and handlers, one after the other
    function GetReferences(Kind: TLfsUIReference; const Name: string): TLfsUIPlaces;
    // The places of the overlays shown at start, one for each of their buttons, in LFS's units
    function StartOverlays: TLfsRects;
    // A screen's layout or a value was changed: who shows it shows it as it is now
    procedure Update;
    // Button elsewhere, as OverlayMove says
    procedure MoveOverlay(Button: TLfsButton);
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
    // FileName was set: what runs the project reads the file again as it begins. False for one loaded by LoadFromFile,
    // which is run as it is now
    property ReadAtRun: boolean read FReadAtRun;
    // Whether FileName is a project LoadFromFile reads (an XML file with its root): false for
    // a layout (.lfsui), any other file and one that is not there
    class function IsProjectFile(const FileName: string): boolean;
    // The About of the project in FileName into List, much faster than by LoadFromFile: it stands at the file's beginning,
    // and only that is parsed. A file where it does not is read whole; one that is no project raises as LoadFromFile does
    class procedure ReadAbout(const FileName: string; List: TStrings);
    // What the project says of itself to those it is given to (<about>), name=value: author, version ... None for a project
    // that says nothing
    property About: TStrings read GetAbout;
    // Whether its script may do what Right names ('commands', 'packets'): a project with an About only what it says there
    function Allows(const Right: string): boolean;
    // The breakpoints and watches of Script and of Test; the component only keeps them
    property ScriptMarks: TLfsUIDebugMarks read FScriptMarks;
    property TestMarks: TLfsUIDebugMarks read FTestMarks;
    // One value of every session, empty for one not set
    property Value[const Name: string]: string read GetValue write SetValue;
  published
    property Screens: TLfsUIScreenItems read FScreens write SetScreens;
    // name=value: the placeholders of every session; a change is sent
    property Values: TStrings read GetValues write SetValues;

    // The project's script, in JavaScript: what a program running the screens may run
    // (TLfsUIProjectRunner); the component only keeps it
    property Script: TStrings read FScript write SetScript;
    // The test of the project, in JavaScript (TLfsUIProjectTester runs it); the component only keeps it
    property Test: TStrings read FTest write SetTest;
    // The project's file, '' for none: the one last loaded or saved, with its path. Set, it is read at run time (a
    // relative name from the program's folder), instead of the screens and values set on the form; in a Group as it
    // begins to run, each time
    property FileName: string read FFileName write SetFileName;
    // A form file has it in the group's Projects
    property Group: TLfsUIProjectGroup read FGroup write SetGroup stored false;
    // Off, it stays among the projects and does not run
    property Enabled: boolean read FEnabled write SetEnabled default true;
  end;

  // A project of a group. One made here, or read from a form file, has a TLfsUIProject of the group's own, with these
  // settings; with Project it stands for one on the form
  TLfsUIProjectItem = class(TCollectionItem)
  private
    FProject: TLfsUIProject; // never nil but as it goes
    FGoing: boolean;
    constructor CreateFor(Collection: TCollection; Project: TLfsUIProject);
    function Group: TLfsUIProjectGroup;
    function IsOwn: boolean;
    procedure MoveTo(Place: Integer);
    function GetFileName: string;
    procedure SetFileName(const Value: string);
    function GetEnabled: boolean;
    procedure SetEnabled(const Value: boolean);
    function GetOverlayMove: string;
    procedure SetOverlayMove(const Value: string);
    function GetProject: TLfsUIProject;
    procedure SetProject(Value: TLfsUIProject);
  protected
    function GetDisplayName: string; override;
    procedure SetIndex(Value: Integer); override;
  public
    constructor Create(Collection: TCollection); override;
    destructor Destroy; override;
    procedure Assign(Source: TPersistent); override;
  published
    // As those of the TLfsUIProject
    property FileName: string read GetFileName write SetFileName stored IsOwn;
    property Enabled: boolean read GetEnabled write SetEnabled stored IsOwn default true;
    property OverlayMove: string read GetOverlayMove write SetOverlayMove stored IsOwn;
    // The one on the form; nil for one of the group's own
    property Project: TLfsUIProject read GetProject write SetProject;
  end;

  TLfsUIProjectItems = class(TOwnedCollection)
  private
    function GetItem(Index: Integer): TLfsUIProjectItem;
    function ItemOf(Project: TLfsUIProject): TLfsUIProjectItem;
  public
    property Items[Index: Integer]: TLfsUIProjectItem read GetItem; default;
  end;

  // Projects that belong together, in an order. Those it makes itself are its own; one on a form comes in by its Group,
  // or by the Project of an entry of Projects
  TLfsUIProjectGroup = class(TComponent, ILfsUIRunnable, ILfsUITestable)
  private
    FProjects: TLfsUIProjectItems;
    FFollowers: TInterfaceList;
    FOnLog: TLfsLogEvent;
    procedure SetProjects(const Value: TLfsUIProjectItems);
    procedure Log(const Text: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // A project of FileName, from the program's folder when it names none. The file is read as it begins to run
    function Add(const FileName: string; const OverlayMove: string = ''): TLfsUIProject;
    // A line of a list: a project's file, from Folder when it names none, and after it move=0,8 (OverlayMove) and run=0
    // (not Enabled), or nothing
    function AddLine(const Line: string; const Folder: string = ''): TLfsUIProject;
    // The projects of a list (.lfsgroup), a text file in UTF-8 with a line for each, # begins a comment; the list
    // written
    procedure AddList(const FileName: string);
    procedure SaveList(const FileName: string);
    // The list as SaveList writes it: another one than before tells that something in it was changed
    function ListText: string;
    // Whether a file is a list, by its name
    class function IsList(const FileName: string): boolean;
    // The project of a file (its FullName), nil for none
    function Find(const FileName: string): TLfsUIProject;
    // None is in it: its own are freed
    procedure Clear;
    function ProjectCount: Integer;
    function ProjectAt(Index: Integer): TLfsUIProject;
    procedure Follow(const Follower: ILfsUIProjectsFollower);
    procedure Unfollow(const Follower: ILfsUIProjectsFollower);
    // The tests of all its projects, each read from its file
    function TestCount: Integer;
    function TestAt(Index: Integer): TLfsUITest;
    // One freed goes out of it
    property Items[Index: Integer]: TLfsUIProject read ProjectAt; default;
  published
    // The same ones, as the Object Inspector and the form file have them
    property Projects: TLfsUIProjectItems read FProjects write SetProjects;
    // What is wrong with a list
    property OnLog: TLfsLogEvent read FOnLog write FOnLog;
  end;

  // One of an element's actions (onclick, ontype), as written in Text: its verb, and what follows the ':' in Arg, of a set
  // its Name and Value too. A function has no verb, Arg is its name
  TLfsUIVerb = (uvFunction, uvGoto, uvBack, uvClose, uvOverlay, uvSet, uvUnknown);
  TLfsUIAction = record
    Text: string;
    Verb: TLfsUIVerb;
    Arg, Name, Value: string;
  end;
  TLfsUIActions = array of TLfsUIAction;

const
  LfsUIVerbNames: array[TLfsUIVerb] of string = ('', 'goto', 'back', 'close', 'overlay', 'set', '');
  LfsUIProjectListExt = '.lfsgroup'; // a list of projects (TLfsUIProjectGroup.AddList)
  // The kinds of screens as a project names them
  LfsUIScreenKindNames: array[TLfsUIScreenKind] of string = ('menu', 'overlay');
  // The placeholders LFS gives a session: its connection's user name and player name
  LfsUIUserPlaceholder = 'user';
  LfsUIPlayerPlaceholder = 'player';
  // What a session's player has speeds in: a project's runner gives it
  LfsUIUnitsPlaceholder = 'units';

// The actions of an onclick or ontype, separated by ';'
function LfsUIActions(const Actions: string): TLfsUIActions;
// A value of a list of name=value, '' for none; and set, which leaves a list alone that has it already
function LfsUIValue(List: TStrings; const Name: string): string;
procedure LfsUISetValue(List: TStrings; const Name, Value: string);

implementation

uses
  Variants, Math;

const
  ProjectTag = 'project';
  AboutTag = 'about';
  ScreenTag = 'screen';
  ValueTag = 'value';
  ScriptTag = 'script';
  TestTag = 'test';
  // The debugger's part: <debug>, in it <script> and <test> with a <breakpoint> and a <watch> each
  DebugTag = 'debug';
  BreakpointTag = 'breakpoint';
  WatchTag = 'watch';
  AboutSize = 4096; // bytes of a project's file in which its <about> is looked for (ReadAbout)

// The root of a project's document, nil when the document is no project
function ProjectRoot(const Doc: IXMLDocument): IXMLNode;
begin
  Result := Doc.DocumentElement;
  if Assigned(Result) and (Result.NodeName <> ProjectTag) then Result := nil;
end;

// The attributes of an <about> added to List
procedure AddAbout(const Node: IXMLNode; List: TStrings);
var
  i: Integer;
begin
  for i := 0 to Node.AttributeNodes.Count - 1 do
    List.Values[Node.AttributeNodes[i].NodeName] := LfsAttr(Node, Node.AttributeNodes[i].NodeName);
end;

// name=value in List, replacing the value there is; an empty value stays in the list
procedure LfsUISetValue(List: TStrings; const Name, Value: string);
var
  i: Integer;
begin
  i := List.IndexOfName(Name);
  if i < 0 then
    List.Add(Name + '=' + Value)
  else if List.ValueFromIndex[i] <> Value then
    List[i] := Name + '=' + Value;
end;

function LfsUIValue(List: TStrings; const Name: string): string;
begin
  if not LfsFindValue(List, Name, Result) then Result := '';
end;

function LfsUIActions(const Actions: string): TLfsUIActions;
var
  Rest: string;
  i, At: Integer;
begin
  Result := nil;
  Rest := Actions + ';';
  while Rest <> '' do
    begin
      i := Pos(';', Rest);
      if Trim(Copy(Rest, 1, i - 1)) <> '' then
        begin
          SetLength(Result, Length(Result) + 1);
          with Result[High(Result)] do
            begin
              Text := Trim(Copy(Rest, 1, i - 1));
              Arg := Text;
              At := Pos(':', Text);
              if At > 0 then
                begin
                  Arg := Trim(Copy(Text, At + 1, MaxInt));
                  At := LfsNameIndex(Trim(Copy(Text, 1, At - 1)), LfsUIVerbNames);
                  if At < 0 then Verb := uvUnknown else Verb := TLfsUIVerb(At);
                end
              else if SameText(Text, LfsUIVerbNames[uvBack]) then
                Verb := uvBack
              else if SameText(Text, LfsUIVerbNames[uvClose]) then
                Verb := uvClose;
              At := Pos('=', Arg + '=');
              Name := Trim(Copy(Arg, 1, At - 1));
              Value := Copy(Arg, At + 1, MaxInt);
            end;
        end;
      Delete(Rest, 1, i);
    end;
end;

{ TLfsUIScreen }

destructor TLfsUIScreen.Destroy;
var
  Home: TLfsUIProject;
begin
  Home := Project;
  if Assigned(Home) and (Home.Edited = Self) then Home.Edited := nil;
  FLoaded.Free;
  inherited;
  if Assigned(Home) then Home.Changing(pcScreens, '', true);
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
  if Value = FOverlayMove then exit;
  Changing(pcHuds, Value);
  try
    FOverlayMove := Value;
    FMoveX := X;
    FMoveY := Y;
  finally
    Changing(pcHuds, Value, true);
  end;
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

{ Those who follow projects }

procedure TellFollowers(Followers: TInterfaceList; Project: TLfsUIProject; Change: TLfsUIProjectChange;
  const Value: string; Done: boolean);
var
  i: Integer;
begin
  for i := Followers.Count - 1 downto 0 do
    (Followers[i] as ILfsUIProjectsFollower).ProjectChange(Project, Change, Value, Done);
end;

{ TLfsUIProjectItem }

constructor TLfsUIProjectItem.Create(Collection: TCollection);
begin
  CreateFor(Collection, TLfsUIProject.Create(TLfsUIProjectItems(Collection).GetOwner as TComponent));
end;

// Project comes into the group
constructor TLfsUIProjectItem.CreateFor(Collection: TCollection; Project: TLfsUIProject);
begin
  FProject := Project;
  inherited Create(Collection);
  Project.FGroup := Group;
  TellFollowers(Group.FFollowers, Project, pcAdded, '', false);
  TellFollowers(Group.FFollowers, Project, pcAdded, '', true);
end;

// Its project goes with it: SetGroup takes it out of the group
destructor TLfsUIProjectItem.Destroy;
begin
  FGoing := true;
  if Assigned(FProject) then
    if IsOwn then FProject.Free else FProject.Group := nil;
  inherited;
end;

procedure TLfsUIProjectItem.Assign(Source: TPersistent);
begin
  if not (Source is TLfsUIProjectItem) then
    inherited
  else if TLfsUIProjectItem(Source).IsOwn then
    begin
      FileName := TLfsUIProjectItem(Source).FileName;
      Enabled := TLfsUIProjectItem(Source).Enabled;
      OverlayMove := TLfsUIProjectItem(Source).OverlayMove;
    end
  else
    Project := TLfsUIProjectItem(Source).Project;
end;

function TLfsUIProjectItem.Group: TLfsUIProjectGroup;
begin
  Result := TLfsUIProjectItems(Collection).GetOwner as TLfsUIProjectGroup;
end;

function TLfsUIProjectItem.IsOwn: boolean;
begin
  Result := FProject.Owner = Group;
end;

function TLfsUIProjectItem.GetDisplayName: string;
begin
  Result := '';
  if Assigned(FProject) then Result := FProject.Title;
  if Assigned(FProject) and (Result = '') then Result := FProject.Name;
  if Result = '' then Result := inherited GetDisplayName;
end;

// By the project, so that its followers are told
procedure TLfsUIProjectItem.SetIndex(Value: Integer);
begin
  FProject.Index := Value;
end;

procedure TLfsUIProjectItem.MoveTo(Place: Integer);
begin
  inherited SetIndex(Place);
end;

function TLfsUIProjectItem.GetFileName: string;
begin
  Result := FProject.FileName;
end;

procedure TLfsUIProjectItem.SetFileName(const Value: string);
begin
  FProject.FileName := Value;
end;

function TLfsUIProjectItem.GetEnabled: boolean;
begin
  Result := FProject.Enabled;
end;

procedure TLfsUIProjectItem.SetEnabled(const Value: boolean);
begin
  FProject.Enabled := Value;
end;

function TLfsUIProjectItem.GetOverlayMove: string;
begin
  Result := FProject.OverlayMove;
end;

procedure TLfsUIProjectItem.SetOverlayMove(const Value: string);
begin
  FProject.OverlayMove := Value;
end;

function TLfsUIProjectItem.GetProject: TLfsUIProject;
begin
  if IsOwn then Result := nil else Result := FProject;
end;

// Value comes into the group by an entry of its own; the two change projects, and that entry goes with the one before
procedure TLfsUIProjectItem.SetProject(Value: TLfsUIProject);
var
  Other: TLfsUIProjectItem;
  Place: Integer;
begin
  if (Value = Project) or (Value = FProject) then exit;
  Place := Index;
  if Value = nil then Value := TLfsUIProject.Create(Group);
  Value.Group := Group;
  Value.Index := Place;
  Other := Group.FProjects.ItemOf(Value);
  Other.FProject := FProject;
  FProject := Value;
  MoveTo(Place);
  Other.Free;
end;

{ TLfsUIProjectItems }

function TLfsUIProjectItems.GetItem(Index: Integer): TLfsUIProjectItem;
begin
  Result := TLfsUIProjectItem(inherited Items[Index]);
end;

function TLfsUIProjectItems.ItemOf(Project: TLfsUIProject): TLfsUIProjectItem;
var
  i: Integer;
begin
  for i := 0 to Count - 1 do
    begin
      Result := Items[i];
      if Result.FProject = Project then exit;
    end;
  Result := nil;
end;

{ TLfsUIProjectGroup }

const
  // Behind a project's file in a list
  MoveKey = ' move=';
  RunKey = ' run=';

constructor TLfsUIProjectGroup.Create(AOwner: TComponent);
begin
  inherited;
  FProjects := TLfsUIProjectItems.Create(Self, TLfsUIProjectItem);
  FFollowers := TInterfaceList.Create;
end;

destructor TLfsUIProjectGroup.Destroy;
begin
  Clear;
  FFollowers.Free;
  FreeAndNil(FProjects);
  inherited;
end;

procedure TLfsUIProjectGroup.SetProjects(const Value: TLfsUIProjectItems);
begin
  FProjects.Assign(Value);
end;

procedure TLfsUIProjectGroup.Log(const Text: string);
begin
  if Assigned(FOnLog) then FOnLog(Self, Text, lkError);
end;

function TLfsUIProjectGroup.ProjectCount: Integer;
begin
  Result := FProjects.Count;
end;

function TLfsUIProjectGroup.ProjectAt(Index: Integer): TLfsUIProject;
begin
  Result := FProjects[Index].FProject;
end;

procedure TLfsUIProjectGroup.Follow(const Follower: ILfsUIProjectsFollower);
begin
  FFollowers.Add(Follower);
end;

procedure TLfsUIProjectGroup.Unfollow(const Follower: ILfsUIProjectsFollower);
begin
  FFollowers.Remove(Follower);
end;

function TLfsUIProjectGroup.TestCount: Integer;
begin
  Result := ProjectCount;
end;

function TLfsUIProjectGroup.TestAt(Index: Integer): TLfsUITest;
begin
  with Items[Index] do
    try
      if ReadAtRun then LoadFromFile(FullName);
    except
      on E: Exception do raise ELfsUIProject.CreateFmt('%s cannot be read: %s', [FullName, Trim(E.Message)]);
    end;
  Result := Items[Index].TestAt(0);
end;

function TLfsUIProjectGroup.Add(const FileName, OverlayMove: string): TLfsUIProject;
begin
  Result := TLfsUIProject.Create(Self);
  try
    Result.OverlayMove := OverlayMove;
    Result.TakeFile(FileName);
    Result.Group := Self;
  except
    Result.Free;
    raise;
  end;
end;

function TLfsUIProjectGroup.AddLine(const Line, Folder: string): TLfsUIProject;
var
  Rest: string;

  // The value behind Key, taken out of Rest
  function Take(const Key: string): string;
  var
    At, Stop: Integer;
  begin
    Result := '';
    At := Pos(Key, LowerCase(Rest));
    if At = 0 then exit;
    Stop := At + Length(Key);
    while (Stop <= Length(Rest)) and (Rest[Stop] <> ' ') do
      Inc(Stop);
    Result := Copy(Rest, At + Length(Key), Stop - At - Length(Key));
    Delete(Rest, At, Stop - At);
  end;

begin
  Rest := Line;
  Result := TLfsUIProject.Create(Self);
  Result.Enabled := Take(RunKey) <> '0';
  try
    Result.OverlayMove := Take(MoveKey);
  except
    on E: Exception do Log(E.Message);
  end;
  Result.TakeFile(LfsFileFrom(Folder, AnsiDequotedStr(Trim(Rest), '"')));
  Result.Group := Self;
end;

procedure TLfsUIProjectGroup.AddList(const FileName: string);
var
  Lines: TStringList;
  i: Integer;
begin
  Lines := TStringList.Create;
  try
    if not FileExists(FileName) then Log('List not found: ' + FileName);
    Lines.Text := LfsFromWide(LfsFileText(FileName));
    for i := 0 to Lines.Count - 1 do
      if (Trim(Lines[i]) <> '') and (Trim(Lines[i])[1] <> '#') then
        AddLine(Lines[i], ExtractFilePath(ExpandFileName(FileName)));
  finally
    Lines.Free;
  end;
end;

procedure TLfsUIProjectGroup.SaveList(const FileName: string);
begin
  LfsWriteFile(FileName, LfsWideToUtf8(LfsToWide(ListText)));
end;

function TLfsUIProjectGroup.ListText: string;
var
  i: Integer;
begin
  Result := '';
  for i := 0 to ProjectCount - 1 do
    if Items[i].FullName <> '' then Result := Result + Items[i].ListLine(Items[i].FullName) + #13#10;
end;

class function TLfsUIProjectGroup.IsList(const FileName: string): boolean;
begin
  Result := SameText(ExtractFileExt(FileName), LfsUIProjectListExt);
end;

function TLfsUIProjectGroup.Find(const FileName: string): TLfsUIProject;
var
  i: Integer;
begin
  for i := 0 to ProjectCount - 1 do
    begin
      Result := Items[i];
      if SameText(Result.FullName, FileName) then exit;
    end;
  Result := nil;
end;

procedure TLfsUIProjectGroup.Clear;
begin
  while ProjectCount > 0 do
    FProjects[0].Free;
end;

{ TLfsUIProject }

constructor TLfsUIProject.Create(AOwner: TComponent);
begin
  inherited;
  FFollowers := TInterfaceList.Create;
  FEnabled := true;
  FScreens := TLfsUIScreenItems.Create(Self, TLfsUIScreen);
  FValues := TStringList.Create;
  FValues.OnChange := ValuesChange;
  FAbout := TStringList.Create;
  FScript := TStringList.Create;
  FTest := TStringList.Create;
  FScriptMarks := TLfsUIDebugMarks.Create;
  FTestMarks := TLfsUIDebugMarks.Create;
end;

destructor TLfsUIProject.Destroy;
begin
  // While it is whole: what runs it closes it
  Group := nil;
  Changing(pcRemoved);
  Changing(pcRemoved, '', true);
  FreeAndNil(FFollowers);
  FreeAndNil(FScreens);
  FAbout.Free;
  FValues.Free;
  FScript.Free;
  FTest.Free;
  FScriptMarks.Free;
  FTestMarks.Free;
  inherited;
end;

function TLfsUIProject.ProjectCount: Integer;
begin
  Result := 1;
end;

function TLfsUIProject.ProjectAt(Index: Integer): TLfsUIProject;
begin
  Result := Self;
end;

function TLfsUIProject.TestCount: Integer;
begin
  Result := 1;
end;

function TLfsUIProject.TestAt(Index: Integer): TLfsUITest;
begin
  Result.Name := Title;
  Result.Source := FTest.Text;
  Result.Folder := ExtractFilePath(FullName);
  Result.Project := Self;
end;

procedure TLfsUIProject.Follow(const Follower: ILfsUIProjectsFollower);
begin
  FFollowers.Add(Follower);
end;

procedure TLfsUIProject.Unfollow(const Follower: ILfsUIProjectsFollower);
begin
  FFollowers.Remove(Follower);
end;

procedure TLfsUIProject.Changing(Change: TLfsUIProjectChange; const Value: string; Done: boolean);
begin
  if FFollowers = nil then exit;
  TellFollowers(FFollowers, Self, Change, Value, Done);
  if Assigned(FGroup) then TellFollowers(FGroup.FFollowers, Self, Change, Value, Done);
end;

procedure TLfsUIProject.SetGroup(const Value: TLfsUIProjectGroup);
var
  Old: TLfsUIProjectGroup;
  Item: TLfsUIProjectItem;
begin
  if Value = FGroup then exit;
  Old := FGroup;
  if Assigned(Old) then
    begin
      TellFollowers(Old.FFollowers, Self, pcRemoved, '', false);
      Item := Old.FProjects.ItemOf(Self);
      Item.FProject := nil;
      Item.Collection := nil;
      if not Item.FGoing then Item.Free;
      FGroup := nil;
      TellFollowers(Old.FFollowers, Self, pcRemoved, '', true);
    end;
  if Assigned(Value) then TLfsUIProjectItem.CreateFor(Value.FProjects, Self);
end;

procedure TLfsUIProject.SetEnabled(const Value: boolean);
begin
  if Value = FEnabled then exit;
  Changing(pcEnabled, iif(Value, '1', '0'));
  try
    FEnabled := Value;
  finally
    Changing(pcEnabled, iif(Value, '1', '0'), true);
  end;
end;

function TLfsUIProject.GetIndex: Integer;
begin
  if Assigned(FGroup) then Result := FGroup.FProjects.ItemOf(Self).Index else Result := -1;
end;

procedure TLfsUIProject.SetIndex(const Value: Integer);
begin
  if (FGroup = nil) or (Value = Index) then exit;
  Changing(pcPlace, IntToStr(Value));
  try
    FGroup.FProjects.ItemOf(Self).MoveTo(Value);
  finally
    Changing(pcPlace, IntToStr(Value), true);
  end;
end;

function TLfsUIProject.FullName: string;
begin
  if FFileName = '' then Result := '' else Result := ExpandFileName(LfsProgramFile(FFileName));
end;

function TLfsUIProject.Title: string;
begin
  Result := LfsFileTitle(FullName);
end;

function TLfsUIProject.ListLine(const FileName: string): string;
begin
  Result := FileName;
  if FOverlayMove <> '' then Result := Result + MoveKey + FOverlayMove;
  if not FEnabled then Result := Result + RunKey + '0';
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

function TLfsUIProject.GetAbout: TStrings;
begin
  Result := FAbout;
end;

function TLfsUIProject.Allows(const Right: string): boolean;
begin
  Result := (FAbout.Count = 0) or (FAbout.Values[Right] = 'true');
end;

procedure TLfsUIProject.SetValues(const Value: TStrings);
begin
  FValues.Assign(Value);
end;

function TLfsUIProject.GetValue(const Name: string): string;
begin
  Result := LfsUIValue(FValues, Name);
end;

procedure TLfsUIProject.SetValue(const Name, Value: string);
begin
  LfsUISetValue(FValues, Name, Value);
end;

procedure TLfsUIProject.ValuesChange(Sender: TObject);
begin
  Update;
end;

procedure TLfsUIProject.Loaded;
begin
  inherited;
  LoadProject;
end;

procedure TLfsUIProject.Update;
begin
  Changing(pcShown, '', true);
end;

{ Projects }

procedure TLfsUIProject.TakeFile(const Value: string);
begin
  FFileName := Value;
  FReadAtRun := Value <> '';
end;

procedure TLfsUIProject.SetFileName(const Value: string);
begin
  if (Value = FFileName) and (FReadAtRun = (Value <> '')) then exit;
  Changing(pcFile, Value);
  try
    TakeFile(Value);
    LoadProject;
  finally
    Changing(pcFile, Value, true);
  end;
end;

// The project file at run time, once the form is read
procedure TLfsUIProject.LoadProject;
begin
  if not FReadAtRun or Assigned(FGroup) or ([csDesigning, csLoading] * ComponentState <> []) then exit;
  LoadFromFile(FullName);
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
  AtRun: boolean;
begin
  Root := ProjectRoot(Doc);
  if Root = nil then raise ELfsUIProject.CreateFmt('%s is not a project', [Source]);
  FValues.BeginUpdate;
  FScreens.BeginUpdate;
  try
    // It stays so when it is its own file that is read
    AtRun := FReadAtRun and SameText(NewFileName, FullName);
    Clear;
    FFileName := NewFileName;
    FReadAtRun := AtRun;
    for i := 0 to Root.ChildNodes.Count - 1 do
      begin
        Node := Root.ChildNodes[i];
        if Node.NodeName = AboutTag then
          AddAbout(Node, FAbout)
        else if Node.NodeName = ValueTag then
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
  FAbout.Clear;
  FValues.Clear;
  FScript.Clear;
  FTest.Clear;
  FScriptMarks.Clear;
  FTestMarks.Clear;
  TakeFile('');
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

class procedure TLfsUIProject.ReadAbout(const FileName: string; List: TStrings);

  // The file up to the end of its <about>, made a project of its own; false when that is none
  function ReadHead: boolean;
  var
    Doc: IXMLDocument;
    Root, Node: IXMLNode;
    Stream: TMemoryStream;
    Head: AnsiString;
    First, Last: Integer;
  begin
    Result := false;
    Head := Copy(LfsFileBytes(FileName), 1, AboutSize);
    First := Pos(AnsiString('<' + AboutTag + ' '), Head);
    if First = 0 then exit;
    Last := Pos(AnsiString('/>'), Copy(Head, First, AboutSize));
    if Last = 0 then exit;
    Head := Copy(Head, 1, First + Last) + AnsiString('</' + ProjectTag + '>');
    Stream := TMemoryStream.Create;
    try
      Stream.WriteBuffer(Head[1], Length(Head));
      Stream.Position := 0;
      Doc := LfsNewXMLDocument;
      try
        Doc.LoadFromStream(Stream);
        Doc.Active := true;
      except
        exit; // cut at another place than its end, such as a '/>' in a text of it
      end;
      Root := ProjectRoot(Doc);
      if Root = nil then exit;
      Node := Root.ChildNodes.FindNode(AboutTag);
      Result := Node <> nil;
      if Result then AddAbout(Node, List);
    finally
      Stream.Free;
    end;
  end;

var
  Project: TLfsUIProject;
begin
  List.Clear;
  if ReadHead then exit;
  Project := TLfsUIProject.Create(nil);
  try
    Project.LoadFromFile(FileName);
    List.Assign(Project.About);
  finally
    Project.Free;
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
  if FAbout.Count > 0 then
    begin
      Node := Root.AddChild(AboutTag);
      for i := 0 to FAbout.Count - 1 do
        Node.Attributes[FAbout.Names[i]] := FAbout.ValueFromIndex[i];
    end;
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
        Items.Add(LfsUIVerbNames[uvSet] + ':' + Names[i]);
    for i := 0 to FScreens.Count - 1 do
      begin
        Screen := FScreens[i];
        if Screen.Name = '' then continue;
        Items.Add(LfsUIVerbNames[uvGoto] + ':' + Screen.Name);
        if Screen.Kind = skOverlay then Items.Add(LfsUIVerbNames[uvOverlay] + ':' + Screen.Name);
      end;
    Items.Add(LfsUIVerbNames[uvBack]);
    Items.Add(LfsUIVerbNames[uvClose]);
    if not Typed then
      for i := 0 to Names.Count - 1 do
        Items.Add(LfsUIVerbNames[uvSet] + ':' + Names[i] + '=');
  finally
    Names.Free;
  end;
end;

{ Actions }

class function TLfsUIProject.ActionMethod(const Actions: string): string;
var
  List: TLfsUIActions;
  i: Integer;
begin
  Result := '';
  List := LfsUIActions(Actions);
  for i := High(List) downto 0 do
    if List[i].Verb = uvFunction then Result := List[i].Arg;
end;

// Actions with Name renamed (a function in the same case only), as they were when they do not have it
function RenamedActions(Kind: TLfsUIReference; const Actions, Name, NewName: string): string;
var
  List: TLfsUIActions;
  Text: string;
  i: Integer;
  Found: boolean;
begin
  Result := '';
  Found := false;
  List := LfsUIActions(Actions);
  for i := 0 to High(List) do
    begin
      Text := List[i].Text;
      case Kind of
        urScreen:
          if (List[i].Verb in [uvGoto, uvOverlay]) and SameText(List[i].Arg, Name) then
            Text := LfsUIVerbNames[List[i].Verb] + ':' + NewName;
        urValue:
          if (List[i].Verb = uvSet) and SameText(List[i].Name, Name) then
            Text := LfsUIVerbNames[uvSet] + ':' + NewName + Copy(List[i].Arg, Pos('=', List[i].Arg + '='), MaxInt);
        urFunction: if (List[i].Verb = uvFunction) and (List[i].Arg = Name) then Text := NewName;
      end;
      Found := Found or (Text <> List[i].Text);
      Result := Result + ';' + Text;
    end;
  if Found then Delete(Result, 1, 1) else Result := Actions;
end;

// The texts and handlers that are others with NewName in the place of Name, as they were; Change: they are so from now on
procedure TLfsUIProject.FollowReferences(Kind: TLfsUIReference; const Name, NewName: string; Change: boolean;
  out Places: TLfsUIPlaces);
var
  Elements: TList;
  i, j: Integer;
  Element: TLfsUIElement;

  // What a text is from now on, Old noted when New is another
  function Renamed(const Old, New: string): string;
  begin
    Result := Old;
    if New = Old then exit;
    SetLength(Places, Length(Places) + 1);
    Places[High(Places)].Screen := FScreens[i];
    Places[High(Places)].Element := Element;
    Places[High(Places)].Text := Old;
    if Change then Result := New;
  end;

  function RenamedText(const Text: string): string;
  begin
    Result := Text;
    if Kind = urValue then
      Result := StringReplace(Text, '{' + Name + '}', '{' + NewName + '}', [rfReplaceAll, rfIgnoreCase]);
  end;

begin
  Places := nil;
  Elements := TList.Create;
  try
    for i := 0 to FScreens.Count - 1 do
      begin
        Elements.Clear;
        FScreens[i].Source.GetElements(Elements);
        if Change then FScreens[i].Source.BeginUpdate;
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
          if Change then FScreens[i].Source.EndUpdate;
        end;
      end;
  finally
    Elements.Free;
  end;
end;

function TLfsUIProject.RenameReferences(Kind: TLfsUIReference; const Name, NewName: string; Count: boolean): Integer;
var
  Places: TLfsUIPlaces;
begin
  FollowReferences(Kind, Name, NewName, not Count, Places);
  Result := Length(Places);
end;

// By a name nothing has: every text that names Name would be another with it
function TLfsUIProject.GetReferences(Kind: TLfsUIReference; const Name: string): TLfsUIPlaces;
begin
  FollowReferences(Kind, Name, Name + #0, false, Result);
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
  List: TLfsUIActions;
  Target: TLfsUIScreen;
  i: Integer;
begin
  List := LfsUIActions(Actions);
  for i := 0 to High(List) do
    case List[i].Verb of
      uvGoto, uvOverlay:
        begin
          Target := FScreens.Find(List[i].Arg);
          if Target = nil then
            raise ELfsUIProject.CreateFmt('Screen %s: %s names no screen', [Screen.DisplayName, List[i].Text]);
          if (List[i].Verb = uvOverlay) and (Target.Kind <> skOverlay) then
            raise ELfsUIProject.CreateFmt('Screen %s: %s is not an overlay', [Screen.DisplayName, List[i].Arg]);
        end;
      uvSet:
        if List[i].Name = '' then
          raise ELfsUIProject.CreateFmt('Screen %s: %s names no value', [Screen.DisplayName, List[i].Text]);
      uvUnknown:
        raise ELfsUIProject.CreateFmt('Screen %s: %s is no action', [Screen.DisplayName, List[i].Text]);
    end;
end;

end.
