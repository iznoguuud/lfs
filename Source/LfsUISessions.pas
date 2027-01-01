{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUISessions;

{$INCLUDE .\LfsDefines.inc}

// A project's in-game screens (TLfsUIProject), shown to each connection on its own.
// - A menu is one at a time on a connection: showing another puts it over the one shown, which
//   Back brings back. An overlay (a HUD) stays on with whichever menu is shown.
// - Each connection has a session (TLfsUISession): its menus, its overlays and its values, the
//   {name} placeholders of the layouts' texts and captions; a value changed sends only the
//   buttons whose text changed, as text updates. The project's values are those of every
//   session (a session's own come first), then {user} and {player}, then what Placeholder gives.
// - A chat message starting with the Prefix of the game (TLfsBaseGame.Prefix, which LFS also keeps
//   for the program), or /i in LFS, followed by a screen's Command shows that screen to the
//   connection that typed it (Command first); without a Prefix only /i.
// - The sessions follow LFS: a connection leaving ends its own, SHIFT+B / SHIFT+I takes the
//   buttons off its screen until they are asked for again, and with the connection to LFS all end.
//   A program with AF_ISF_LOCAL reaches only the screen of its own computer (UCID 0).
// - Screens shown together need ClickIDs of their own: showing one that shares a ClickID with
//   another shown raises ELfsUIProject, as does an action that does not resolve.

interface

uses
  SysUtils, Classes, InSim, LfsTypes, LfsGame, LfsUI, LfsUILayout, LfsUIProject;

type
  TLfsUISessions = class;

  TLfsUISession = class
  private
    FSessions: TLfsUISessions;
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
    function GetProject: TLfsUIProject;
    function GetMenu: TLfsUIScreen;
    function GetLanguage: string;
    function GetValue(const Name: string): string;
    procedure SetValue(const Name, Value: string);
    procedure ValuesChange(Sender: TObject);
    function Lookup(const Name: string; var Value: string): boolean;
    function Filled(const Text: string): string;
    procedure CheckTogether(Menu: TLfsUIScreen; Overlays: TList);
    procedure ScreenChanged(Screen: TLfsUIScreen; Shown: boolean);
    procedure Render;
    procedure FreeButtons;
    procedure DropGone;
    procedure TakeNames;
  public
    constructor Create(Sessions: TLfsUISessions; UCID: Byte);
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
    // The player has taken the buttons off their screen (SHIFT+B, SHIFT+I)
    property Hidden: boolean read FHidden;
    property Project: TLfsUIProject read GetProject;
    property UCID: Byte read FUCID;
    // Set only for one LFS tells no user name of
    property UserName: string read FUserName write FUserName;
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

  // The connections that see a project's screens, each with a session, on a game of their own. A descendant runs the
  // project (TLfsUIProjectRun): it gives the packets and is told what happens
  TLfsUISessions = class
  private
    FSessions: TList;
    // With AF_ISF_LOCAL: this computer's connection on the host (0 in single player, and until it
    // is known: a /i or prefix command gives it, as does a connection LFS calls not remote)
    FLocalUCID: Byte;
    FUserNames: array[Byte] of string;
    FAdmins: set of Byte;
    FPlayerNames: array[Byte] of string;
    FLanguages: array[Byte] of string;
    function GetSession(Index: Integer): TLfsUISession;
    function GetSessionCount: Integer;
    // The Prefix of the game (a chat line starting with it is a command); #0 for none
    function CommandPrefix: Char;
    procedure HandlePacket(const Packet);
    procedure Joined(const Packet: IS_NCN);
    function NewNames(UCID: Byte): boolean;
    procedure EndSession(Session: TLfsUISession);
    procedure ButtonPressed(UCID, ClickID: Byte; IsType: boolean; CFlags: Byte; const Text: string);
    // Here: a command only this computer can have typed (/i, a prefix line)
    procedure CommandTyped(UCID: Byte; const Text: string; Here: boolean);
    procedure SetLocalUCID(UCID: Byte);
    procedure RunActions(Session: TLfsUISession; Button: TLfsButton; const Actions: string;
      IsType: boolean; CFlags: Byte; const Text: string);
  protected
    FProject: TLfsUIProject;
    FGame: TLfsBaseGame; // nil while the project is closed
    FUI: TLfsUI; // on it
    // A packet of FGame
    procedure SessionPacket(const Packet);
    // LFS answered (IS_VER): this computer's session starts, the others as LFS tells of them. The connection ended:
    // every session does
    procedure Connected; virtual;
    procedure Disconnected; virtual;
    procedure SessionStart(Session: TLfsUISession); virtual; abstract;
    procedure SessionEnd(Session: TLfsUISession); virtual; abstract;
    // LFS told the names of a session that was there already, for the first time or anew
    procedure Named(Session: TLfsUISession); virtual; abstract;
    // A connection has another player name now, one the program does not reach too (its session -1)
    procedure Renamed(UCID: Integer; const Name, OldName: string); virtual; abstract;
    procedure ScreenShown(Session: TLfsUISession; Screen: TLfsUIScreen; Shown: boolean); virtual; abstract;
    // A button clicked (CFlags) or its text typed (IsType, Text), after its actions
    procedure Pressed(Session: TLfsUISession; Button: TLfsButton; IsType: boolean; CFlags: Byte;
      const Text: string); virtual; abstract;
    // Handled leaves out the screen of that command
    procedure Command(Session: TLfsUISession; const Command, Params: string;
      var Handled: boolean); virtual; abstract;
    // A {name} that no value gives
    procedure Placeholder(Session: TLfsUISession; const Name: string; var Value: string;
      var Found: boolean); virtual; abstract;
    // Its buttons as they are about to be shown, their texts filled in: a descendant can change them
    procedure Dress(Session: TLfsUISession; Button: TLfsButton); virtual;
    // Text as it is to be shown to the session's player, its values put in
    function TextFor(Session: TLfsUISession; const Text: string): string; virtual; abstract;
    // A name in the actions that is no action
    procedure Method(Session: TLfsUISession; Button: TLfsButton; const Name: string; IsType: boolean; CFlags: Byte;
      const Text: string); virtual; abstract;
  public
    constructor Create(Project: TLfsUIProject);
    destructor Destroy; override;
    property Project: TLfsUIProject read FProject;
    // Its game is connected
    function Active: boolean;
    // A local program (AF_ISF_LOCAL): it reaches only this computer's screen, session 0
    function Local: boolean;
    property Sessions[Index: Integer]: TLfsUISession read GetSession;
    property SessionCount: Integer read GetSessionCount;
    // The session of a connection, made when it has none (UCID 0 - 254)
    function Session(UCID: Byte): TLfsUISession;
    // The session of a connection; nil for none
    function Find(UCID: Byte): TLfsUISession;
    // The session of a connection as LFS names it (a host's id): with AF_ISF_LOCAL 0 for this
    // computer's connection; -1 for one the program does not reach
    function SessionUCID(UCID: Byte): Integer;
    // The player name of a connection as LFS numbers it, one the program does not reach too; '' for none
    function ConnectionName(UCID: Byte): string;
    // A chat line that starts with the Prefix of the game: a command
    function IsCommandLine(const Text: string): boolean;
    // On a connection's session; 255: on each connection the program reaches
    procedure Show(UCID: Byte; const Name: string);
    procedure Hide(UCID: Byte; const Name: string);
    procedure CloseMenus(UCID: Byte);
    // Every session sends every button again
    procedure Refresh;
    // Every session sends what changed
    procedure Update;
    // Screens of the project are gone: no session shows them any more
    procedure DropGone;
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

// The command typed in LFS a packet has: a line of /i (IS_III), with or without the prefix before it, or a chat line
// that starts with it (IS_MSO); '' for none. Both have the connection's UCID at the same place
function LfsUITypedCommand(const Packet; Prefix: Char): string;
// It was typed on this computer, or for a host's game to hear: no chat line another InSim program hears too
function LfsUITypedHere(const Packet): boolean;
// What a chat line says, after its driver's name: LFS text, whatever code page the name left it in
function LfsChatText(const Packet: IS_MSO): string;

implementation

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

{ TLfsUISession }

constructor TLfsUISession.Create(Sessions: TLfsUISessions; UCID: Byte);
begin
  inherited Create;
  FSessions := Sessions;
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

function TLfsUISession.GetProject: TLfsUIProject;
begin
  Result := FSessions.FProject;
end;

function TLfsUISession.GetMenu: TLfsUIScreen;
begin
  if FMenus.Count > 0 then Result := FMenus.Last else Result := nil;
end;

function TLfsUISession.GetValue(const Name: string): string;
begin
  Result := LfsUIValue(FValues, Name);
end;

procedure TLfsUISession.SetValue(const Name, Value: string);
begin
  LfsUISetValue(FValues, Name, Value);
end;

procedure TLfsUISession.ValuesChange(Sender: TObject);
begin
  Update;
end;

function TLfsUISession.GetLanguage: string;
begin
  Result := FSessions.FLanguages[FUCID];
end;

// The names of its connection, as LFS last gave them (this computer's, for a local program's 0)
procedure TLfsUISession.TakeNames;
var
  UCID: Byte;
begin
  UCID := FUCID;
  if FSessions.Local then UCID := FSessions.FLocalUCID;
  FUserName := FSessions.FUserNames[UCID];
  FAdmin := UCID in FSessions.FAdmins;
  FPlayerName := FSessions.FPlayerNames[UCID];
end;

// An element's text with its values
function TLfsUISession.Filled(const Text: string): string;
begin
  Result := FSessions.TextFor(Self, LfsExpandPlaceholders(Text, FValues, Lookup));
end;

// After the session's own values: those of every session, the names, then Placeholder
function TLfsUISession.Lookup(const Name: string; var Value: string): boolean;
begin
  Result := LfsFindValue(Project.Values, Name, Value);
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
    FSessions.Placeholder(Self, Name, Value, Result);
end;

function TLfsUISession.Showing(const Name: string): boolean;
var
  Screen: TLfsUIScreen;
begin
  Screen := Project.Screens.Find(Name);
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
  if Assigned(Screen) then FSessions.ScreenShown(Self, Screen, Shown);
end;

procedure TLfsUISession.Show(const Name: string);
var
  Screen: TLfsUIScreen;
begin
  Screen := Project.Screens.Find(Name);
  if Screen = nil then raise ELfsUIProject.CreateFmt('There is no screen %s', [Name]);
  Show(Screen);
end;

procedure TLfsUISession.Show(Screen: TLfsUIScreen);
var
  Old: TLfsUIScreen;
  Overlays: TList;
  i: Integer;
begin
  Project.Check(Screen);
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
  Screen := Project.Screens.Find(Name);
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

procedure TLfsUISession.DropGone;

  function Gone(Screen: Pointer): boolean;
  var
    i: Integer;
  begin
    Result := false;
    for i := 0 to Project.Screens.Count - 1 do
      if Project.Screens[i] = Screen then exit;
    Result := true;
  end;

  procedure DropFrom(List: TList);
  var
    i: Integer;
  begin
    for i := List.Count - 1 downto 0 do
      if Gone(List[i]) then List.Delete(i);
  end;

var
  i: Integer;
begin
  DropFrom(FOverlays);
  DropFrom(FMenus);
  for i := 0 to CLICKID_MAX do
    if Assigned(FScreenOf[i]) and Gone(FScreenOf[i]) then FScreenOf[i] := nil;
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
  if FHidden or not FSessions.Active then exit;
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
              if Screen.Kind = skOverlay then Project.MoveOverlay(Button);
              Button.Text := Filled(Element.Text);
              Button.Caption := Filled(Element.Caption);
              FSessions.Dress(Self, Button);
              ScreenOf[Button.ClickID] := Screen;
            end;
        end;
      FShown.Show(FSessions.FUI, FUCID, Buttons);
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

{ TLfsUISessions }

constructor TLfsUISessions.Create(Project: TLfsUIProject);
begin
  inherited Create;
  FProject := Project;
  FSessions := TList.Create;
end;

destructor TLfsUISessions.Destroy;
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    TLfsUISession(FSessions[i]).Free;
  FSessions.Free;
  inherited;
end;

function TLfsUISessions.GetSession(Index: Integer): TLfsUISession;
begin
  Result := FSessions[Index];
end;

function TLfsUISessions.GetSessionCount: Integer;
begin
  Result := FSessions.Count;
end;

function TLfsUISessions.Active: boolean;
begin
  Result := Assigned(FGame) and FGame.Active;
end;

function TLfsUISessions.Local: boolean;
begin
  Result := Assigned(FGame) and (AF_ISF_LOCAL in FGame.Flags);
end;

procedure TLfsUISessions.Dress(Session: TLfsUISession; Button: TLfsButton);
begin
end;

function TLfsUISessions.CommandPrefix: Char;
begin
  if Assigned(FGame) then Result := Char(FGame.Prefix) else Result := #0;
end;

function TLfsUISessions.IsCommandLine(const Text: string): boolean;
begin
  Result := HasPrefix(Text, CommandPrefix);
end;

function TLfsUISessions.ConnectionName(UCID: Byte): string;
begin
  Result := FPlayerNames[UCID];
end;

// The session of what a connection typed: with AF_ISF_LOCAL only this computer's (0), which
// the host may name by its own id of the connection; -1 for none
function TLfsUISessions.SessionUCID(UCID: Byte): Integer;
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

function TLfsUISessions.Find(UCID: Byte): TLfsUISession;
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

function TLfsUISessions.Session(UCID: Byte): TLfsUISession;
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
    SessionStart(Result);
    for i := 0 to FProject.Screens.Count - 1 do
      if FProject.Screens[i].AutoShow then Result.Show(FProject.Screens[i]);
  finally
    Result.EndUpdate;
  end;
end;

procedure TLfsUISessions.EndSession(Session: TLfsUISession);
begin
  FSessions.Remove(Session);
  try
    if not (csDestroying in FProject.ComponentState) then SessionEnd(Session);
  finally
    Session.Free;
  end;
end;

procedure TLfsUISessions.Show(UCID: Byte; const Name: string);
var
  i: Integer;
begin
  if UCID <> 255 then
    Session(UCID).Show(Name)
  else
    for i := 0 to FSessions.Count - 1 do
      TLfsUISession(FSessions[i]).Show(Name);
end;

procedure TLfsUISessions.Hide(UCID: Byte; const Name: string);
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    if (UCID = 255) or (TLfsUISession(FSessions[i]).UCID = UCID) then
      TLfsUISession(FSessions[i]).Hide(Name);
end;

procedure TLfsUISessions.CloseMenus(UCID: Byte);
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    if (UCID = 255) or (TLfsUISession(FSessions[i]).UCID = UCID) then
      TLfsUISession(FSessions[i]).Close;
end;

procedure TLfsUISessions.Refresh;
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    TLfsUISession(FSessions[i]).Refresh;
end;

procedure TLfsUISessions.Update;
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    TLfsUISession(FSessions[i]).Update;
end;

procedure TLfsUISessions.DropGone;
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    TLfsUISession(FSessions[i]).DropGone;
end;

{ Packets }

// In their order; the session sends what they changed once they all ran
procedure TLfsUISessions.RunActions(Session: TLfsUISession; Button: TLfsButton;
  const Actions: string; IsType: boolean; CFlags: Byte; const Text: string);
var
  List: TLfsUIActions;
  i: Integer;
begin
  List := LfsUIActions(Actions);
  for i := 0 to High(List) do
    case List[i].Verb of
      uvFunction: Method(Session, Button, List[i].Arg, IsType, CFlags, Text);
      uvGoto: Session.Show(List[i].Arg);
      uvBack: Session.Back;
      uvClose: Session.Close;
      uvOverlay: if Session.Showing(List[i].Arg) then Session.Hide(List[i].Arg) else Session.Show(List[i].Arg);
      uvSet: if IsType then Session.Value[List[i].Arg] := Text else Session.Value[List[i].Name] := List[i].Value;
    end;
end;

// An error of a layout or an action is the application's (its error dialog), not the socket's:
// the packets after it are still handled
procedure TLfsUISessions.SessionPacket(const Packet);
begin
  try
    HandlePacket(Packet);
  except
    if Assigned(ApplicationHandleException) then ApplicationHandleException(Self) else raise;
  end;
end;

procedure TLfsUISessions.HandlePacket(const Packet);
var
  Session: TLfsUISession;
  OldName: string;
begin
  case TByteArray(Packet)[1] of
    ISP_VER: Connected;
    ISP_NONE: Disconnected;
    ISP_NCN: Joined(IS_NCN(Packet));
    ISP_NCI:
      begin
        FLanguages[IS_NCI(Packet).UCID] := LfsLanguageCode(IS_NCI(Packet).Language);
        // A {name} can be another text now
        Session := Find(IS_NCI(Packet).UCID);
        if not Local and Assigned(Session) then Session.Update;
      end;
    ISP_CPR:
      with IS_CPR(Packet) do
        begin
          OldName := FPlayerNames[UCID];
          FPlayerNames[UCID] := LfsStr(PName);
          if not Local then NewNames(UCID) else if UCID = FLocalUCID then NewNames(0);
          // LFS sends it for another number plate too
          if (OldName <> '') and (OldName <> FPlayerNames[UCID]) then
            Renamed(SessionUCID(UCID), FPlayerNames[UCID], OldName);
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
    ISP_BTC: with IS_BTC(Packet) do ButtonPressed(UCID, ClickID, false, CFlags, '');
    ISP_BTT: with IS_BTT(Packet) do ButtonPressed(UCID, ClickID, true, 0, LfsStr(Text));
    ISP_MSO, ISP_III:
      CommandTyped(IS_III(Packet).UCID, LfsUITypedCommand(Packet, CommandPrefix), LfsUITypedHere(Packet));
  end;
end;

// The buttons of every session again, the connections asked for (their names, AutoShow)
procedure TLfsUISessions.Connected;
var
  i: Integer;
begin
  for i := 0 to FSessions.Count - 1 do
    TLfsUISession(FSessions[i]).FHidden := false;
  Refresh;
  if Local then Session(0);
  FGame.Commands.Tiny(TINY_NCN, 1);
end;

// LFS took the buttons away and the next connection ids mean other people: every session ends,
// this computer's (0) too, so that a connection starts as the first did (the AutoShow screens,
// the sessions started again)
procedure TLfsUISessions.Disconnected;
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
end;

// With AF_ISF_LOCAL the names are kept for every connection, session 0 taking those of this
// computer's: the connection LFS calls not remote. On the host's computer that is the host (0) too, so it counts
// only while there is no other
procedure TLfsUISessions.Joined(const Packet: IS_NCN);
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
  if (UCID < 255) and not NewNames(UCID) then Session(UCID);
end;

// The session shows the names its connection has now; false without one
function TLfsUISessions.NewNames(UCID: Byte): boolean;
var
  Session: TLfsUISession;
begin
  Session := Find(UCID);
  Result := Assigned(Session);
  if not Result then exit;
  Session.TakeNames;
  Session.Update;
  Named(Session);
end;

// A button of a session clicked (IsType false, CFlags) or its text typed (Text): the actions of
// its element first
procedure TLfsUISessions.ButtonPressed(UCID, ClickID: Byte; IsType: boolean; CFlags: Byte;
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
    Pressed(Session, Button, IsType, CFlags, Text);
  finally
    Session.EndUpdate;
  end;
end;

// This computer's connection on the host: session 0 takes its names
procedure TLfsUISessions.SetLocalUCID(UCID: Byte);
begin
  FLocalUCID := UCID;
  Session(0);
  NewNames(0);
end;

// LFS gives a /i command to the InSim programs of the computer it was typed on, and a prefix line
// stays on it: with AF_ISF_LOCAL they are this computer's whatever connection they name (which
// tells it its connection); a chat line counts when it is this computer's connection's. A screen
// with that Command shows unless the command was handled
procedure TLfsUISessions.CommandTyped(UCID: Byte; const Text: string; Here: boolean);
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
  Name := LfsFirstWord(Text, Params);
  if Name = '' then exit;
  Screen := FProject.Screens.FindCommand(Name);
  Session := Self.Session(UCID);
  Handled := false;
  Command(Session, Name, Params, Handled);
  if not Handled and Assigned(Screen) then Session.Show(Screen);
end;

end.
