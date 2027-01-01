{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUISettingsMenu;

{$INCLUDE .\LfsDefines.inc}

// The menu in LFS in which an admin changes the settings of the projects a TLfsUIProjectRunner runs: /i run settings, a
// script's showSettings. Its screens are a project without a script (LfsUISettingsMenu.lfsproj, a resource): Projects, and
// Settings of the one chosen, ten to a page.
// - It is the runner's own, on a game of its own beside the projects': they do not know of it, and no script can change
//   another project's settings.
// - Whoever clicks is asked for anew at each change (TLfsUIProjectRunner.AskAdmin), which then calls Allowed.
// - A change is in the project's file at once; its script is loaded again as the runner says (SettleSettings), or by
//   Load now.
// - Keys and what a project may reach on the web are left out (TLfsUISetting.Guarded).

interface

uses
  SysUtils, Classes, Math, InSim, LfsTypes, LfsConfig, LfsGame, LfsUI, LfsUIProject, LfsUISessions, LfsUISettings,
  LfsUIProjectRunner;

type
  // What a click in the menu wants done, once LFS has told that it was an admin's
  TLfsUISettingAct = (saType, saNext, saOwn, saLoad);

  TLfsUISettingAsk = class
  private
    FAct: TLfsUISettingAct;
    FRun: Integer; // the Number of the project
    FName, FText: string; // the setting, what was typed
  end;

  TLfsUISettingsMenu = class(TLfsUISessions)
  private
    FRunner: TLfsUIProjectRunner;
    function RunOf(Session: TLfsUISession): TLfsUIProjectRun;
    procedure FillProjects(Session: TLfsUISession);
    procedure FillSettings(Session: TLfsUISession; Run: TLfsUIProjectRun);
    procedure Fill(Session: TLfsUISession);
    procedure Ask(Session: TLfsUISession; Act: TLfsUISettingAct; const Name: string = ''; const Text: string = '');
    function Change(Run: TLfsUIProjectRun; Asked: TLfsUISettingAsk; const By: string): string;
  protected
    procedure SessionStart(Session: TLfsUISession); override;
    procedure SessionEnd(Session: TLfsUISession); override;
    procedure Named(Session: TLfsUISession); override;
    procedure Renamed(UCID: Integer; const Name, OldName: string); override;
    procedure ScreenShown(Session: TLfsUISession; Screen: TLfsUIScreen; Shown: boolean); override;
    procedure Pressed(Session: TLfsUISession; Button: TLfsButton; IsType: boolean; CFlags: Byte;
      const Text: string); override;
    procedure Command(Session: TLfsUISession; const Command, Params: string; var Handled: boolean); override;
    procedure Placeholder(Session: TLfsUISession; const Name: string; var Value: string; var Found: boolean); override;
    procedure Dress(Session: TLfsUISession; Button: TLfsButton); override;
    function TextFor(Session: TLfsUISession; const Text: string): string; override;
    procedure Method(Session: TLfsUISession; Button: TLfsButton; const Name: string; IsType: boolean; CFlags: Byte;
      const Text: string); override;
  public
    // On Game, which is its own from then on
    constructor Create(Runner: TLfsUIProjectRunner; Game: TLfsBaseGame);
    destructor Destroy; override;
    // On the player's screen: the projects, or the settings of Run
    procedure Open(UCID: Byte; Run: TLfsUIProjectRun);
    // A packet of LFS's: the clicks and what ends a session, or takes the buttons off a screen
    procedure Take(const Packet; Len: Integer);
    // LFS told that UCID, the player By, is an admin: what they asked for is done
    procedure Allowed(UCID: Byte; const By: string; Asked: TLfsUISettingAsk);
    // The settings of Run are on somebody's screen
    function Shows(Run: TLfsUIProjectRun): boolean;
  end;

implementation

{$R LfsUISettingsMenu.res}

const
  MenuResource = 'LFSUISETTINGSMENU';
  ProjectsScreen = 'Projects';
  SettingsScreen = 'Settings';
  Rows = 10;
  // The numbers of its buttons
  NextID = 5;
  LoadID = 7;
  FirstID = 20; // the first row's
  RowIDs = 3; // of one row
  ValuePart = 2; // which of them has a setting's value; the one before has the second line of its title
  TitleChars = 74; // in a line
  StatusChars = 110;
  MostTyped = 95; // characters LFS's dialog takes

type
  // What a session has of the menu on its screen
  TPage = class
    Run: Integer; // the Number of the project whose settings it shows, -1 for none
    First: array[boolean] of Integer; // the first row's place among the projects, and (true) among the settings
    Status: string;
    // Of each row, '' for one that is empty: the setting or the project's name
    Names: array[0..Rows - 1] of string;
    Runs: array[0..Rows - 1] of Integer; // ... the project's Number
    Typed: array[0..Rows - 1] of boolean; // its value is typed, not clicked through
    Whole: array[0..Rows - 1] of boolean; // ... and the button has all of it: the dialog begins with it
    Changed: array[0..Rows - 1] of boolean; // it is not the project's own
    constructor Create;
  end;

constructor TPage.Create;
begin
  inherited;
  Run := -1;
end;

function PageOf(Session: TLfsUISession): TPage;
begin
  Result := TObject(Session.Data) as TPage;
end;

// Count things from the page's First on; the page's place among all as '2/4', First moved to where a page is
function PageText(Count: Integer; var First: Integer): string;
begin
  First := Rows * EnsureRange(First div Rows, 0, Max(Count - 1, 0) div Rows);
  Result := Format('%d/%d', [First div Rows + 1, Max(Count - 1, 0) div Rows + 1]);
end;

{ TLfsUISettingsMenu }

constructor TLfsUISettingsMenu.Create(Runner: TLfsUIProjectRunner; Game: TLfsBaseGame);
var
  Screens: TLfsUIProject;
begin
  Screens := TLfsUIProject.Create(nil);
  inherited Create(Screens);
  FRunner := Runner;
  FGame := Game;
  FUI := TLfsUI.Create(nil);
  FUI.Game := Game;
  FUI.OnPacket := SessionPacket;
  Screens.LoadFromXML(LfsResourceText(HInstance, MenuResource));
end;

destructor TLfsUISettingsMenu.Destroy;
var
  i: Integer;
begin
  for i := 0 to SessionCount - 1 do
    PageOf(Sessions[i]).Free;
  FUI.Free;
  FGame.Free;
  FGame := nil;
  inherited;
  FProject.Free;
end;

function TLfsUISettingsMenu.RunOf(Session: TLfsUISession): TLfsUIProjectRun;
var
  i: Integer;
begin
  for i := 0 to FRunner.RunCount - 1 do
    begin
      Result := FRunner.Runs[i];
      if Result.Number = PageOf(Session).Run then exit;
    end;
  Result := nil;
end;

function TLfsUISettingsMenu.Shows(Run: TLfsUIProjectRun): boolean;
var
  i: Integer;
begin
  Result := false;
  for i := 0 to SessionCount - 1 do
    if Sessions[i].Showing(SettingsScreen) and (RunOf(Sessions[i]) = Run) then Result := true;
end;

{ What it shows }

procedure TLfsUISettingsMenu.FillProjects(Session: TLfsUISession);
var
  Page: TPage;
  Run: TLfsUIProjectRun;
  Row: Integer;
begin
  Page := PageOf(Session);
  Session['page'] := PageText(FRunner.RunCount, Page.First[false]);
  for Row := 0 to Rows - 1 do
    begin
      Page.Names[Row] := '';
      Session[Format('p%dt', [Row])] := '';
      if Page.First[false] + Row < FRunner.RunCount then
        begin
          Run := FRunner.Runs[Page.First[false] + Row];
          Page.Names[Row] := Run.Project.Title;
          Page.Runs[Row] := Run.Number;
          Session[Format('p%dt', [Row])] := Run.SettingsText(true) +
            iif(Run.NewSettings, ', waiting', '');
        end;
      Session[Format('p%dn', [Row])] := LfsToLiteral(Page.Names[Row]);
    end;
end;

procedure TLfsUISettingsMenu.FillSettings(Session: TLfsUISession; Run: TLfsUIProjectRun);
var
  Page: TPage;
  Settings: TLfsUISettings;
  Setting: TLfsUISetting;
  Shown: TList;
  Lines: TStringList;
  Name, Value: string;
  i, Row: Integer;
begin
  Page := PageOf(Session);
  Session['project'] := LfsToLiteral(Run.Project.Title);
  Shown := TList.Create;
  Lines := TStringList.Create;
  Settings := nil;
  try
    Settings := Run.Settings;
    for i := 0 to Settings.Count - 1 do
      if not Settings[i].Guarded then Shown.Add(Settings[i]);
    Session['page'] := PageText(Shown.Count, Page.First[true]);
    Session['info'] := Run.SettingsText(true) +
      iif(Shown.Count < Settings.Count, '. Keys and web addresses only at the computer this runs on', '');
    for Row := 0 to Rows - 1 do
      begin
        Name := Format('s%d', [Row]);
        Lines.Clear;
        Value := '';
        Page.Names[Row] := '';
        if Page.First[true] + Row < Shown.Count then
          begin
            Setting := Shown[Page.First[true] + Row];
            Page.Names[Row] := Setting.Name;
            Page.Changed[Row] := Setting.Changed;
            Value := Setting.Shown(Setting.Value);
            Page.Typed[Row] := (Setting.Kind <> stSwitch) and (Setting.Choices.Count = 0) and
              (Length(LfsToLiteral(Setting.Value)) <= MostTyped);
            Page.Whole[Row] := (Value <> '') and (Value = Setting.Value);
            if Value = '' then Value := '-';
            LfsWrap(Setting.Title + iif(Setting.Range = '', '', ' (' + Setting.Range + ')'), TitleChars, Lines);
            Session[Name + 'c'] := LfsToLiteral(Setting.Title + iif(Setting.Allowed = '', '', ' (' + Setting.Allowed + ')'));
          end;
        while Lines.Count < 2 do
          Lines.Add('');
        if Lines.Count > 2 then Lines[1] := Lines[1] + ' ...';
        Session[Name + 'a'] := LfsToLiteral(Lines[0]);
        Session[Name + 'b'] := LfsToLiteral(Lines[1]);
        Session[Name + 'v'] := LfsToLiteral(LfsShortened(Value, MostTyped));
      end;
  finally
    Settings.Free;
    Lines.Free;
    Shown.Free;
  end;
  Session['load'] := iif(Run.NewSettings, 'Load now', '');
  Session['status'] := LfsToLiteral(LfsShortened(Page.Status, StatusChars));
  if not Run.NewSettings then
    Session['hint'] := 'The project''s own value again: a right click, or default where a value is typed'
  else if FRunner.Racing then
    Session['hint'] := 'Kept. The project is loaded again with them when the race has ended'
  else
    Session['hint'] := 'Kept. The project is loaded again with them as you leave this page';
end;

// The projects, when the one whose settings were shown is gone or cannot be read
procedure TLfsUISettingsMenu.Fill(Session: TLfsUISession);
var
  Run: TLfsUIProjectRun;
begin
  Session.BeginUpdate;
  try
    Run := RunOf(Session);
    if Assigned(Run) then
      try
        FillSettings(Session, Run);
        Session.Show(SettingsScreen);
        exit;
      except
        on E: Exception do Run.Log(E.Message, true, lkError);
      end;
    PageOf(Session).Run := -1;
    FillProjects(Session);
    Session.Show(ProjectsScreen);
  finally
    Session.EndUpdate;
  end;
end;

procedure TLfsUISettingsMenu.Open(UCID: Byte; Run: TLfsUIProjectRun);
var
  Shown: TLfsUISession;
begin
  Shown := Session(UCID);
  PageOf(Shown).Status := '';
  PageOf(Shown).First[true] := 0;
  if Assigned(Run) then PageOf(Shown).Run := Run.Number else PageOf(Shown).Run := -1;
  Fill(Shown);
  // Another project's can have been on the screen
  FRunner.SettleSettings;
end;

procedure TLfsUISettingsMenu.Dress(Session: TLfsUISession; Button: TLfsButton);
var
  Page: TPage;
  Row, Part: Integer;
  OfSettings: boolean;
begin
  Page := PageOf(Session);
  OfSettings := Session.Showing(SettingsScreen);
  if OfSettings and (Button.ClickID = LoadID) and (Button.Text = '') then Button.Style := 0;
  Row := (Button.ClickID - FirstID) div RowIDs;
  Part := (Button.ClickID - FirstID) mod RowIDs;
  if (Button.ClickID < FirstID) or (Row >= Rows) or (Part <> iif(OfSettings, ValuePart, 0)) then exit;
  if Page.Names[Row] = '' then
    begin
      Button.Style := 0;
      Button.TypeIn := 0;
      Button.Caption := '';
    end
  else if OfSettings then
    begin
      if Page.Changed[Row] then Button.Color := bcTitle;
      if Page.Typed[Row] then
        Button.InitText := Page.Whole[Row]
      else
        begin
          Button.TypeIn := 0;
          Button.Caption := '';
        end;
    end;
end;

{ What is clicked }

procedure TLfsUISettingsMenu.Take(const Packet; Len: Integer);
begin
  if not (TLfsBuffer(Packet)[1] in [ISP_BTC, ISP_BTT, ISP_BFN, ISP_CNL]) then exit;
  FGame.Put(ikInSim, Packet, Len);
  FGame.Process;
end;

procedure TLfsUISettingsMenu.Ask(Session: TLfsUISession; Act: TLfsUISettingAct; const Name, Text: string);
var
  Asked: TLfsUISettingAsk;
begin
  Asked := TLfsUISettingAsk.Create;
  Asked.FAct := Act;
  Asked.FRun := PageOf(Session).Run;
  Asked.FName := Name;
  Asked.FText := Text;
  FRunner.AskAdmin(Session.UCID, '', Asked);
end;

procedure TLfsUISettingsMenu.Method(Session: TLfsUISession; Button: TLfsButton; const Name: string; IsType: boolean;
  CFlags: Byte; const Text: string);
var
  Page: TPage;
  Row: Integer;
  OfSettings: boolean;
begin
  Page := PageOf(Session);
  OfSettings := Session.Showing(SettingsScreen);
  Row := (Button.ClickID - FirstID) div RowIDs;
  if Name = 'loadClick' then
    Ask(Session, saLoad)
  else if Name = 'pageClick' then
    begin
      Page.First[OfSettings] := Page.First[OfSettings] + iif(Button.ClickID = NextID, Rows, -Rows);
      Fill(Session);
    end
  else if Name = 'listClick' then
    begin
      Page.Run := -1;
      Page.Status := '';
      Fill(Session);
    end
  else if Page.Names[Row] = '' then
    // A click on a row that was emptied meanwhile
  else if Name = 'pickClick' then
    begin
      Page.Run := Page.Runs[Row];
      Page.First[true] := 0;
      Fill(Session);
    end
  else if IsType then
    Ask(Session, saType, Page.Names[Row], LfsFromLiteral(Text))
  else if CFlags and ISB_RMB <> 0 then
    Ask(Session, saOwn, Page.Names[Row])
  else
    Ask(Session, saNext, Page.Names[Row]);
end;

procedure TLfsUISettingsMenu.Allowed(UCID: Byte; const By: string; Asked: TLfsUISettingAsk);
var
  Session: TLfsUISession;
  Run: TLfsUIProjectRun;
  i: Integer;
begin
  Session := Find(UCID);
  // Closed meanwhile, or on another project
  if (Session = nil) or not Session.Showing(SettingsScreen) or (PageOf(Session).Run <> Asked.FRun) then exit;
  Run := RunOf(Session);
  if Assigned(Run) then
    if Asked.FAct <> saLoad then
      PageOf(Session).Status := Change(Run, Asked, By)
    else
      begin
        if Run.NewSettings then Run.Reload;
        PageOf(Session).Status := Run.Line;
      end;
  // Others can look at the same project
  for i := 0 to SessionCount - 1 do
    if Assigned(Sessions[i].Menu) then Fill(Sessions[i]);
end;

// The answer for the page
function TLfsUISettingsMenu.Change(Run: TLfsUIProjectRun; Asked: TLfsUISettingAsk; const By: string): string;
var
  Settings: TLfsUISettings;
  Setting: TLfsUISetting;
  Text: string;
  Switches: boolean;
begin
  Text := Asked.FText;
  if Asked.FAct <> saType then
    begin
      Settings := nil;
      try
        try
          Settings := Run.Settings;
        except
          on E: Exception do Result := E.Message;
        end;
        if Settings = nil then exit;
        Setting := Settings.Find(Asked.FName);
        Result := Asked.FName + ': the project has it no more';
        if Setting = nil then exit;
        Switches := Setting.Kind = stSwitch;
        Result := Format('%s is longer than the %d characters LFS takes: change it at the computer this runs on',
          [Setting.Name, MostTyped]);
        if Asked.FAct = saOwn then Text := Setting.Quoted(Setting.Own)
        else if Switches then Text := iif(Setting.Value = 'true', 'false', 'true')
        else if Setting.Choices.Count = 0 then exit
        else Text := Setting.Choices[(Setting.Choices.IndexOf(Setting.Value) + 1) mod Setting.Choices.Count];
      finally
        Settings.Free;
      end;
    end;
  Run.ChangeSetting(Asked.FName, Text, By, Result);
end;

{ What its sessions tell }

procedure TLfsUISettingsMenu.SessionStart(Session: TLfsUISession);
begin
  Session.Data := TPage.Create;
end;

procedure TLfsUISettingsMenu.SessionEnd(Session: TLfsUISession);
begin
  PageOf(Session).Free;
  Session.Data := nil;
  FRunner.SettleSettings;
end;

procedure TLfsUISettingsMenu.ScreenShown(Session: TLfsUISession; Screen: TLfsUIScreen; Shown: boolean);
begin
  if Shown then FRunner.Shared.MenuShown(Self, Session.UCID) else FRunner.SettleSettings;
end;

// What no value gives is empty
procedure TLfsUISettingsMenu.Placeholder(Session: TLfsUISession; const Name: string; var Value: string;
  var Found: boolean);
begin
  Value := '';
  Found := true;
end;

function TLfsUISettingsMenu.TextFor(Session: TLfsUISession; const Text: string): string;
begin
  Result := Text;
end;

// The rest is nothing to it: the names, what is clicked beside its actions, commands, which are the runner's
procedure TLfsUISettingsMenu.Named(Session: TLfsUISession);
begin
end;

procedure TLfsUISettingsMenu.Renamed(UCID: Integer; const Name, OldName: string);
begin
end;

procedure TLfsUISettingsMenu.Pressed(Session: TLfsUISession; Button: TLfsButton; IsType: boolean; CFlags: Byte;
  const Text: string);
begin
end;

procedure TLfsUISettingsMenu.Command(Session: TLfsUISession; const Command, Params: string; var Handled: boolean);
begin
end;

end.
