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

unit LfsUI_Common;

// What the windows of LfsUI Studio, LfsUI Runner and LfsUI Player share: the program's name and the caption naming the
// document, message boxes over the active window, menus of a list's lines, the files opened last, where a window and its
// panes were left, the help file beside the program, and their theme, one choice for all: set as the program starts,
// before a form's unit.

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, {$IFDEF UNICODE} UITypes, {$ENDIF} Dialogs, StdCtrls, ExtCtrls,
  Menus, ActnList, ComCtrls, IniFiles, Math, LfsTypes, LfsSplitPanel, ThemeUi;

// A folder chosen in Windows' dialog, which begins in Folder, in the middle of the window; false: none
function ChooseFolder(const Title: string; var Folder: string): boolean;

// The name of the theme the user has chosen; a new one is in use (Painter.Theme) from the next start on, and so is one
// that was not there before
function ChosenTheme: string;
// Whether the message boxes of this program are in the colours of the theme, else in Windows' own: its own choice, kept
// in its settings file, in the section of Form's name. Read as Form is made, with Default without a choice
procedure ReadThemedMessages(Form: TForm; Default: boolean);
// The button Theme on Form's title bar, as Form is made: it drops the menu of all themes, the one in use checked, with
// the tint and the message boxes (Windows' border stays round the windows). OnApply gets each choice
procedure AddThemeButton(Form: TForm; OnApply: TApplyThemeEvent);
// Keeps a choice in that menu: another theme or its tint for the next start of all the programs, or the theme in
// use, which takes back one that waits; the message boxes of this one, which have it already
procedure KeepTheme(const Theme: string; Options: TThemeOptions);
// The theme chosen, or its tint, is not in use yet, and the user wants the program to start again for it now. Ends: what
// that would end, '' for nothing
function WantsRestart(const Ends: string): boolean;

var
  // What is wrong with files of the user's own themes, in the folder Themes beside the program: a line for each
  ThemeProblems: string;

// The program's name: Application.Title as the .dpr sets it, taken the first time it is asked for (afterwards the
// title follows the caption, which names the document)
function ProgramName: string;

// An address, or a file, opened with what Windows has for it; a program with its Parameters
procedure OpenLink(const Address: string; const Parameters: string = '');
// A program of LfsUI, beside this one, started; an exception when it is not there
procedure StartProgram(const Name: string; const Parameters: string = '');
// The insim=<file> this program was started with, for one it starts; '' without one
function InSimParameter: string;

// Form's caption 'Document - Program' ('Program' without a document), the application's title with it: a Delphi 7
// program's taskbar button is the application's window (with MainFormOnTaskbar it is the form's)
procedure SetProgramCaption(Form: TForm; const Document: string);

const
  // Behind a document's name there: whether it has changes that are not saved
  ModifiedMarks: array[boolean] of string = ('', '*');

// A name as the caption of a menu item or an action: an & in it is shown, no key
function MenuText(const Name: string): string;
// Menu's items above Line, the separator before those that stay, made anew: one for each of Names, its place there (from
// 0) the Tag. Numbered: with 1 to 9, then 0, as its key; else the menu's AutoHotkeys is maManual, or the VCL underlines a
// letter of each
procedure FillMenu(Menu, Line: TMenuItem; Names: TStrings; OnClick: TNotifyEvent; Numbered: boolean);

// The help file beside the program, Help.chm (one for all the programs), opened in Windows' HTML Help at the page
// made of the document Name (LfsJsApi: LfsJsApi.md), without one at the program's own; at its Section, a heading as a
// link in the document names it (quick-start)
procedure OpenHelp(Name: string = ''; const Section: string = '');

// Every action of List brought up to date, for a state that begins while the program is busy: by themselves they are
// only when it is idle
procedure RefreshActions(List: TActionList);

// Row Index of List, added when it is the next one, with Cells in its columns. A text is set only when it differs: a
// list is refreshed in place
function SetRow(List: TListView; Index: Integer; const Cells: array of string): TListItem;
// The rows from Count on removed
procedure CutRows(List: TListView; Count: Integer);

type
  TMoveRow = procedure(From, Place: Integer) of object;

// The selected row of List can be dragged with the mouse, not by its box: it takes the place of the row under the mouse
// at once, and the row beyond comes into view. OnMove moves what it stands for and sets the rows' texts; the row at
// Place is selected after. The list's own OnMouseDown is called first
procedure MakeRowsMovable(List: TListView; OnMove: TMoveRow);

// Text at the head of List, there once; no more than Max lines
procedure PutFirst(List: TStrings; const Text: string; Max: Integer);

// The lines of List in a section of their own: Count, then <Key>0 ...
procedure ReadList(Ini: TIniFile; const Section, Key: string; List: TStrings);
procedure WriteList(Ini: TIniFile; const Section, Key: string; List: TStrings);

type
  TOpenFile = procedure(const FileName: string) of object;

  // The files opened last, the latest first and Max of them: numbered in Item, a menu's, and in Popup, on the arrow of a
  // tool button, each of which begins with a separator, the files above it. One chosen goes to OnOpen; without any both
  // are off
  TRecentFiles = class(TComponent)
  private
    FItem: TMenuItem;
    FPopup: TPopupMenu;
    FItemLine, FPopupLine: TMenuItem; // the separators
    FOnOpen: TOpenFile;
    FFiles: TStringList;
    FMax: Integer;
    FKept: boolean;
    FOnChange: TNotifyEvent;
    procedure SetMax(Value: Integer);
    procedure ReadSettings;
    procedure Changed;
    procedure ItemClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent; Item: TMenuItem; Popup: TPopupMenu; OnOpen: TOpenFile); reintroduce;
    destructor Destroy; override;
    procedure Add(const FileName: string);
    procedure Remove(const FileName: string);
    procedure Clear;
    procedure Read(Ini: TIniFile);
    procedure Write(Ini: TIniFile);
    // Those of the program's settings file, in which each change is kept at once from then on: a program that is ended from
    // outside keeps them too, and one that runs twice those of both
    procedure Keep;
    property Files: TStringList read FFiles;
    // Fewer: the oldest go
    property Max: Integer read FMax write SetMax;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

const
  DefaultRecentCount = 10;

type
  // The layout of a form as its user left it, in the section of its name: its bounds, its monitor, whether it is
  // maximized, and its panes, those a bar sizes: Keys names each. The sizes are kept with the DPI the form had. Not
  // Placed: the panes alone, for a form that is shown inside another one
  TWindowLayout = class(TComponent)
  private
    FForm: TForm;
    FPanes: TStringList; // the keys, the panes as their objects
    FPlaced: boolean;
    function KeptSize(Ini: TCustomIniFile; const Key: string; Default: Integer): Integer;
    procedure ReadPlacement(Ini: TCustomIniFile);
    procedure WritePlacement(Ini: TCustomIniFile);
  public
    constructor Create(Form: TForm; const Keys: array of string; const Panes: array of TLfsSplitPanel;
      Placed: boolean = true); reintroduce;
    destructor Destroy; override;
    // While the form is still hidden
    procedure Read(Ini: TCustomIniFile); overload;
    procedure Write(Ini: TCustomIniFile); overload;
    // From and to the settings file of the program
    procedure Read; overload;
    procedure Write; overload;
  end;

// Windows' message box (MessageDlg) centred over the active window (the main window when none is)
function Ask(const Text: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons): Integer; overload;
// ... its buttons named by Captions, in the order of TMsgDlgBtn; Default, from 0, is the one Enter presses. Link: an
// address mbHelp opens, the box stays
function Ask(const Text: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons;
  const Captions: array of string; Default: Integer = 0; const Link: string = ''): Integer; overload;

type
  // Saves the document: true when it was. AsNew: to another file
  TSaveDocument = function(AsNew: boolean): boolean of object;

// Changes of the document Name, which is about to go: true when they were saved, or are not wanted; false when it stays
function MayDrop(const Name: string; Save: TSaveDocument): boolean;

type
  TCondition = function: boolean of object;

// A box with Text and Cancel until Condition, asked five times a second, is true; false when cancelled
function WaitUntil(const Text: string; Condition: TCondition): boolean;

// Another name for Name asked for: false when it stays as it is
function AskNewName(const Name: string; out NewName: string): boolean;
// The value Name of Values (name=value) is NewName; false, and told, when it cannot be
function RenameValue(Values: TStrings; const Name, NewName: string): boolean;

implementation

{$WARN UNIT_PLATFORM OFF} // FileCtrl

uses
  Types, MultiMon, ShellAPI, CommCtrl, Consts, FileCtrl, LfsDialogs, LfsUIRelease;

const
  ThemeKey = 'Theme';
  FirstTheme = 'Cool Breeze'; // without a choice, or when the one chosen is gone
  TintKeys: array[boolean] of string = ('TintedPanes', 'TintedPanesDark'); // of the light themes, of the dark ones
  MessagesKey = 'ThemedMessageBoxes';

var
  MessagesSection: string;
  MessagesThemed: boolean;

function ChosenTheme: string;
begin
  Result := SharedSetting(ThemeKey, FirstTheme);
  if SameText(Result, 'Flat') then Result := 'System'; // the name it was kept by before
end;

// Whether the panes of the chosen theme have a tint of the window's colour. The light themes and the dark ones each have
// a choice of their own; without one the dark ones have the tint
function TintedPanes: boolean;
var
  Dark: boolean;
begin
  Dark := ThemeUi_IsDark(ChosenTheme);
  Result := SharedSetting(TintKeys[Dark], Ord(Dark)) <> 0;
end;

procedure SetTintedPanes(Value: boolean);
begin
  if Value <> TintedPanes then SetSharedSetting(TintKeys[ThemeUi_IsDark(ChosenTheme)], Ord(Value));
end;

procedure ReadThemedMessages(Form: TForm; Default: boolean);
begin
  MessagesSection := Form.Name;
  with SettingsFile do
    try
      MessagesThemed := ReadBool(MessagesSection, MessagesKey, Default);
    finally
      Free;
    end;
  ThemeUi_SetMessageDialogs(MessagesThemed);
end;

procedure AddThemeButton(Form: TForm; OnApply: TApplyThemeEvent);
var
  Popup: TPopupMenu;
  Button: TThemeUiCaptionButton;
begin
  Popup := TPopupMenu.Create(Form);
  ThemeUi_FillMenu(Popup.Items, OnApply, [toTinted, toMessageDialogs]);
  Button := TThemeUiCaptionButton.Create(Form);
  Button.Caption := 'Theme';
  Button.DropArrow := true;
  Button.Menu := Popup;
end;

procedure KeepTheme(const Theme: string; Options: TThemeOptions);
begin
  if (toMessageDialogs in Options) <> MessagesThemed then
    begin
      MessagesThemed := not MessagesThemed;
      with SettingsFile do
        try
          WriteBool(MessagesSection, MessagesKey, MessagesThemed);
        finally
          Free;
        end;
      exit;
    end;
  if Theme <> ChosenTheme then SetSharedSetting(ThemeKey, Theme);
  if Theme = Painter.Theme then
    begin
      SetTintedPanes(toTinted in Options);
      // Nothing to see of it in this theme: the menu shows the choice at once
      if not ThemeUi_CanTint(Theme) then ThemeUi_SetTint(toTinted in Options);
    end
  // A dark theme gets the tint when a light one was there, a light one what the light ones had
  else if ThemeUi_IsDark(Theme) and not ThemeUi_IsDark(Painter.Theme) then
    SetTintedPanes(true);
end;
function WantsRestart(const Ends: string): boolean;
var
  Text: string;
begin
  Result := (ChosenTheme <> Painter.Theme) or
    (TintedPanes <> Painter.Tinted) and ThemeUi_CanTint(Painter.Theme);
  if not Result then exit;
  Text := Format('The new theme comes with the next start. Restart %s now?', [ProgramName]);
  if Ends <> '' then Text := Text + Format(#13#10'What runs now ends then: %s.', [Ends]);
  Result := Ask(Text, mtConfirmation, [mbYes, mbCancel], ['&Restart', '&Later']) = mrYes;
end;

type
  // A list view's rows dragged (MakeRowsMovable), owned by the list
  TRowMover = class(TComponent)
  private
    FList: TListView;
    FOnMove: TMoveRow;
    FOnDown: TMouseEvent; // the list's own
    FDragging: boolean; // the mouse went down on the selected row, not on its box
    procedure MouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure MouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure MouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  end;

  // What a box with buttons of its own (ShowBox) does while it is there
  TBox = record
    Link: string; // Ask's
    Condition: TCondition; // WaitUntil's
    Met: boolean; // it is true
    Asking: boolean; // it can run messages of its own, and must not be asked again meanwhile
  end;
  PBox = ^TBox;

  TBoxes = class
    class procedure ShowError(Sender: TObject; E: Exception);
  end;

var
  FProgramName: string;

// A file can be made in Folder, which is there
function ChooseFolder(const Title: string; var Folder: string): boolean;
begin
  LfsCenterDialog(true);
  try
    Result := SelectDirectory(Title, '', Folder);
  finally
    LfsCenterDialog(false);
  end;
end;

function ProgramName: string;
begin
  if FProgramName = '' then FProgramName := Application.Title;
  Result := FProgramName;
end;

procedure OpenLink(const Address, Parameters: string);
begin
  ShellExecute(0, 'open', PChar(Address), PChar(Parameters), nil, SW_SHOWNORMAL);
end;

// The file Name beside the program, which has to be there
function FileBeside(const Name: string): string;
begin
  Result := LfsProgramFile(Name);
  if not FileExists(Result) then raise Exception.CreateFmt('%s is not there', [Result]);
end;

procedure StartProgram(const Name, Parameters: string);
begin
  OpenLink(FileBeside(Name), Parameters);
end;

function InSimParameter: string;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to ParamCount do
    if LfsIsParam(ParamStr(i), 'insim') then Result := Result + '"' + ParamStr(i) + '" ';
end;

procedure SetProgramCaption(Form: TForm; const Document: string);
begin
  if Document = '' then Form.Caption := ProgramName else Form.Caption := Document + ' - ' + ProgramName;
  Application.Title := Form.Caption;
end;

function MenuText(const Name: string): string;
begin
  Result := StringReplace(Name, '&', '&&', [rfReplaceAll]);
end;

// An item is freed: Delete would only take it out of the menu
procedure FillMenu(Menu, Line: TMenuItem; Names: TStrings; OnClick: TNotifyEvent; Numbered: boolean);
var
  i: Integer;
  Item: TMenuItem;
begin
  while Menu.IndexOf(Line) > 0 do
    Menu.Items[0].Free;
  for i := 0 to Names.Count - 1 do
    begin
      Item := TMenuItem.Create(Menu);
      Item.Caption := MenuText(Names[i]);
      if Numbered then Item.Caption := Format('&%d %s', [(i + 1) mod 10, Item.Caption]);
      Item.Tag := i;
      Item.OnClick := OnClick;
      Menu.Insert(i, Item);
    end;
end;

procedure OpenHelp(Name: string = ''; const Section: string = '');
const
  HelpFile = 'Help.chm';
var
  FileName: string;
begin
  FileName := FileBeside(HelpFile);
  if Name = '' then Name := ChangeFileExt(ExtractFileName(Application.ExeName), '');
  Name := Name + '.htm';
  if Section <> '' then Name := Name + '#' + Section;
  if ShellExecute(Application.Handle, 'open', 'hh.exe', PChar('"' + FileName + '::/' + Name + '"'), nil,
    SW_SHOWNORMAL) <= 32 then
    raise Exception.CreateFmt('%s cannot be opened', [FileName]);
end;

procedure RefreshActions(List: TActionList);
var
  i: Integer;
begin
  for i := 0 to List.ActionCount - 1 do
    List[i].Update;
end;

procedure PutFirst(List: TStrings; const Text: string; Max: Integer);
var
  i: Integer;
begin
  i := List.IndexOf(Text);
  if i >= 0 then List.Delete(i);
  List.Insert(0, Text);
  while List.Count > Max do
    List.Delete(List.Count - 1);
end;

procedure ReadList(Ini: TIniFile; const Section, Key: string; List: TStrings);
var
  i: Integer;
begin
  List.Clear;
  for i := 0 to Ini.ReadInteger(Section, 'Count', 0) - 1 do
    List.Add(Ini.ReadString(Section, Key + IntToStr(i), ''));
end;

procedure WriteList(Ini: TIniFile; const Section, Key: string; List: TStrings);
var
  i: Integer;
begin
  Ini.EraseSection(Section);
  Ini.WriteInteger(Section, 'Count', List.Count);
  for i := 0 to List.Count - 1 do
    Ini.WriteString(Section, Key + IntToStr(i), List[i]);
end;

{ TRecentFiles }

const
  // In the program's settings
  RecentSection = 'MRU';
  RecentKey = 'File';

constructor TRecentFiles.Create(AOwner: TComponent; Item: TMenuItem; Popup: TPopupMenu; OnOpen: TOpenFile);
begin
  inherited Create(AOwner);
  FItem := Item;
  FPopup := Popup;
  FItemLine := Item.Items[0];
  FPopupLine := Popup.Items[0];
  FOnOpen := OnOpen;
  FFiles := TStringList.Create;
  FMax := DefaultRecentCount;
  Changed;
end;

destructor TRecentFiles.Destroy;
begin
  FFiles.Free;
  inherited;
end;

procedure TRecentFiles.Changed;
var
  Ini: TIniFile;
begin
  FillMenu(FItem, FItemLine, FFiles, ItemClick, true);
  FillMenu(FPopup.Items, FPopupLine, FFiles, ItemClick, true);
  FItem.Enabled := FFiles.Count > 0;
  FPopup.AutoPopup := FItem.Enabled;
  if FKept then
    begin
      Ini := SettingsFile;
      try
        Write(Ini);
      finally
        Ini.Free;
      end;
    end;
  if Assigned(FOnChange) then FOnChange(Self);
end;

procedure TRecentFiles.ItemClick(Sender: TObject);
var
  FileName: string; // its own: the list is read anew meanwhile
begin
  FileName := FFiles[(Sender as TMenuItem).Tag];
  FOnOpen(FileName);
end;

procedure TRecentFiles.SetMax(Value: Integer);
begin
  FMax := Math.Max(0, Value);
  while FFiles.Count > FMax do
    FFiles.Delete(FFiles.Count - 1);
  Changed;
end;

procedure TRecentFiles.Add(const FileName: string);
begin
  if FKept then ReadSettings;
  PutFirst(FFiles, FileName, FMax);
  Changed;
end;

procedure TRecentFiles.Remove(const FileName: string);
var
  i: Integer;
begin
  if FKept then ReadSettings;
  i := FFiles.IndexOf(FileName);
  if i < 0 then exit;
  FFiles.Delete(i);
  Changed;
end;

procedure TRecentFiles.Clear;
begin
  FFiles.Clear;
  Changed;
end;

procedure TRecentFiles.Read(Ini: TIniFile);
begin
  ReadList(Ini, RecentSection, RecentKey, FFiles);
  Changed;
end;

procedure TRecentFiles.Write(Ini: TIniFile);
begin
  WriteList(Ini, RecentSection, RecentKey, FFiles);
end;

// They are not written for having been read
procedure TRecentFiles.Keep;
begin
  ReadSettings;
  Changed;
  FKept := true;
end;

// As the settings file has them now: another one of the program can have changed them
procedure TRecentFiles.ReadSettings;
var
  Ini: TIniFile;
begin
  Ini := SettingsFile;
  try
    ReadList(Ini, RecentSection, RecentKey, FFiles);
  finally
    Ini.Free;
  end;
end;

{ TWindowLayout }

constructor TWindowLayout.Create(Form: TForm; const Keys: array of string; const Panes: array of TLfsSplitPanel; Placed: boolean);
var
  i: Integer;
begin
  inherited Create(Form);
  FForm := Form;
  FPlaced := Placed;
  FPanes := TStringList.Create;
  for i := 0 to High(Keys) do
    FPanes.AddObject(Keys[i], Panes[i]);
end;

destructor TWindowLayout.Destroy;
begin
  FPanes.Free;
  inherited;
end;

const
  ClosedKey = 'Closed'; // the names of the panes that are closed, those without a key too
  DpiKey = 'Dpi'; // what the sizes are for
  MonitorKey = 'Monitor'; // its ID
  MonitorAreaKey = 'MonitorArea'; // where it was, as TMonitorPlace.Area

function IsPane(Component: TComponent): boolean;
begin
  Result := (Component is TLfsSplitPanel) and (TLfsSplitPanel(Component).Splitter <> nil);
end;

// The size Key for the DPI the form has now
function TWindowLayout.KeptSize(Ini: TCustomIniFile; const Key: string; Default: Integer): Integer;
var
  Dpi: Integer;
begin
  Result := Ini.ReadInteger(FForm.Name, Key, 0);
  Dpi := Ini.ReadInteger(FForm.Name, DpiKey, 0);
  if Result <= 0 then Result := Default
  else if Dpi > 0 then Result := MulDiv(Result, FForm.PixelsPerInch, Dpi);
end;

// A pane without a size kept is as designed, one of 0 too, as a closed one was kept once
procedure TWindowLayout.Read(Ini: TCustomIniFile);
var
  Closed: TStringList;
  i, Kept: Integer;
begin
  if FPlaced then ReadPlacement(Ini);
  for i := 0 to FPanes.Count - 1 do
    begin
      Kept := KeptSize(Ini, FPanes[i], 0);
      if Kept > 0 then TLfsSplitPanel(FPanes.Objects[i]).PaneSize := Kept;
    end;
  if not Ini.ValueExists(FForm.Name, ClosedKey) then exit;
  Closed := TStringList.Create;
  try
    Closed.CommaText := Ini.ReadString(FForm.Name, ClosedKey, '');
    for i := 0 to FForm.ComponentCount - 1 do
      if IsPane(FForm.Components[i]) then
        TLfsSplitPanel(FForm.Components[i]).Closed := Closed.IndexOf(FForm.Components[i].Name) >= 0;
  finally
    Closed.Free;
  end;
end;

procedure TWindowLayout.Write(Ini: TCustomIniFile);
var
  Closed: TStringList;
  i: Integer;
begin
  if FPlaced then WritePlacement(Ini);
  Ini.WriteInteger(FForm.Name, DpiKey, FForm.PixelsPerInch);
  for i := 0 to FPanes.Count - 1 do
    Ini.WriteInteger(FForm.Name, FPanes[i], TLfsSplitPanel(FPanes.Objects[i]).PaneSize);
  Closed := TStringList.Create;
  try
    for i := 0 to FForm.ComponentCount - 1 do
      if IsPane(FForm.Components[i]) and TLfsSplitPanel(FForm.Components[i]).Closed then Closed.Add(FForm.Components[i].Name);
    Ini.WriteString(FForm.Name, ClosedKey, Closed.CommaText);
  finally
    Closed.Free;
  end;
end;

procedure TWindowLayout.Read;
var
  Ini: TIniFile;
begin
  Ini := SettingsFile;
  try
    Read(Ini);
  finally
    Ini.Free;
  end;
end;

procedure TWindowLayout.Write;
var
  Ini: TIniFile;
begin
  Ini := SettingsFile;
  try
    Write(Ini);
  finally
    Ini.Free;
  end;
end;

type
  TMonitorPlace = record
    ID: string; // of the monitor itself: Windows' numbers change as one is added or taken away
    Area: string; // Bounds as a text: left, top, right, bottom
    Bounds: TRect;
    Room: TRect; // without the taskbar, as a window's normal bounds count: from the monitor's corner on
  end;

function ReadMonitor(Monitor: HMONITOR; out Place: TMonitorPlace): boolean;
const
  EDD_GET_DEVICE_INTERFACE_NAME = 1;
var
  Info: TMonitorInfoEx;
  // TDisplayDevice, which ends before the ID in Delphi 7
  Device: packed record
    Size: DWORD;
    Name: array[0..31] of Char;
    Text: array[0..127] of Char;
    Flags: DWORD;
    ID, Key: array[0..127] of Char;
  end;
begin
  FillChar(Info, SizeOf(Info), 0);
  Info.cbSize := SizeOf(TMonitorInfo) + CCHDEVICENAME * SizeOf(Char); // Delphi's record is longer, and refused
  Result := GetMonitorInfo(Monitor, @Info);
  if not Result then exit;
  FillChar(Device, SizeOf(Device), 0);
  Device.Size := SizeOf(Device);
  EnumDisplayDevices(@Info.szDevice, 0, PDisplayDevice(@Device)^, EDD_GET_DEVICE_INTERFACE_NAME);
  Place.ID := Device.ID;
  if Place.ID = '' then Place.ID := Info.szDevice;
  Place.Bounds := Info.rcMonitor;
  Place.Area := Format('%d,%d,%d,%d', [Info.rcMonitor.Left, Info.rcMonitor.Top, Info.rcMonitor.Right,
    Info.rcMonitor.Bottom]);
  Place.Room := Info.rcWork;
  OffsetRect(Place.Room, Info.rcMonitor.Left - Info.rcWork.Left, Info.rcMonitor.Top - Info.rcWork.Top);
end;

function FindMonitor(const ID: string; out Place: TMonitorPlace): boolean;
var
  i: Integer;
begin
  Result := true;
  for i := 0 to Screen.MonitorCount - 1 do
    if ReadMonitor(Screen.Monitors[i].Handle, Place) and (Place.ID = ID) then exit;
  Result := false;
end;

// R in Room, smaller where it must be
function FitIn(const R, Room: TRect): TRect;
var
  W, H: Integer;
begin
  W := Min(R.Right - R.Left, Room.Right - Room.Left);
  H := Min(R.Bottom - R.Top, Room.Bottom - Room.Top);
  Result := Bounds(EnsureRange(R.Left, Room.Left, Room.Right - W), EnsureRange(R.Top, Room.Top, Room.Bottom - H), W, H);
end;

// The normal bounds (workspace coordinates, as GetWindowPlacement gives them) set while the window is still hidden, and
// maximized when it was, on the monitor it was on: at its new place when the monitors were moved, on the nearest one
// when it is gone. Where the monitor or the DPI is not as it was all of the window is brought into view. As designed the
// first time.
procedure TWindowLayout.ReadPlacement(Ini: TCustomIniFile);
var
  Placement: TWindowPlacement;
  Monitor: TMonitorPlace;
  Area: TStringList;
  At: TPoint;
  R: TRect;
  ID: string;
  Pass: Integer;
  AsKept: boolean;

  // For the DPI the form has now
  function KeptBounds: TRect;
  begin
    Result := Bounds(At.X, At.Y, KeptSize(Ini, 'Width', FForm.Width), KeptSize(Ini, 'Height', FForm.Height));
  end;

begin
  if not Ini.SectionExists(FForm.Name) then exit;
  At := Point(Ini.ReadInteger(FForm.Name, 'Left', FForm.Left), Ini.ReadInteger(FForm.Name, 'Top', FForm.Top));
  R := KeptBounds;
  ID := Ini.ReadString(FForm.Name, MonitorKey, '');
  if (ID <> '') and FindMonitor(ID, Monitor) then
    begin
      Area := TStringList.Create;
      try
        Area.CommaText := Ini.ReadString(FForm.Name, MonitorAreaKey, '');
        AsKept := Area.CommaText = Monitor.Area;
        if not AsKept and (Area.Count = 4) then
          begin
            Inc(At.X, Monitor.Bounds.Left - StrToIntDef(Area[0], Monitor.Bounds.Left));
            Inc(At.Y, Monitor.Bounds.Top - StrToIntDef(Area[1], Monitor.Bounds.Top));
          end;
      finally
        Area.Free;
      end;
    end
  else
    begin
      AsKept := (ID = '') and (MonitorFromRect(@R, MONITOR_DEFAULTTONULL) <> 0);
      if not ReadMonitor(MonitorFromRect(@R, MONITOR_DEFAULTTONEAREST), Monitor) then exit;
    end;
  FForm.Position := poDesigned;
  // Not maximized while it is placed: a hidden window that is, as the form file can have it, stays on its monitor, and
  // is maximized there. Both states are set: the form file's is only the default for a first start
  FForm.WindowState := wsNormal;
  SetWindowLong(FForm.Handle, GWL_STYLE, GetWindowLong(FForm.Handle, GWL_STYLE) and not WS_MAXIMIZE);
  FillChar(Placement, SizeOf(Placement), 0);
  Placement.length := SizeOf(Placement);
  Placement.showCmd := SW_HIDE;
  // Twice, as the monitor can have another DPI: a VCL that follows it has scaled the form then, its new bounds too. Not
  // until that is over: a window on two monitors could go from one to the other with each size
  for Pass := 1 to 2 do
    begin
      R := KeptBounds;
      if not AsKept or (Ini.ReadInteger(FForm.Name, DpiKey, FForm.PixelsPerInch) <> FForm.PixelsPerInch) then
        R := FitIn(R, Monitor.Room);
      Placement.rcNormalPosition := R;
      SetWindowPlacement(FForm.Handle, @Placement);
    end;
  if Ini.ReadInteger(FForm.Name, 'ShowCmd', SW_SHOWNORMAL) = SW_SHOWMAXIMIZED then FForm.WindowState := wsMaximized;
end;

// The normal bounds, and maximized or normal: a window closed minimized opens as it was before it was minimized
procedure TWindowLayout.WritePlacement(Ini: TCustomIniFile);
var
  Placement: TWindowPlacement;
  Monitor, Normal: TMonitorPlace;
  R: TRect;
begin
  Placement.length := SizeOf(Placement);
  if not GetWindowPlacement(FForm.Handle, @Placement) then exit;
  R := Placement.rcNormalPosition;
  if ReadMonitor(MonitorFromWindow(FForm.Handle, MONITOR_DEFAULTTONEAREST), Monitor) then
    begin
      // One that was put to an edge of another monitor, or maximized there, has its normal bounds where it was before
      if ReadMonitor(MonitorFromRect(@R, MONITOR_DEFAULTTONEAREST), Normal) and (Normal.ID <> Monitor.ID) then
        OffsetRect(R, Monitor.Bounds.Left - Normal.Bounds.Left, Monitor.Bounds.Top - Normal.Bounds.Top);
      Ini.WriteString(FForm.Name, MonitorKey, Monitor.ID);
      Ini.WriteString(FForm.Name, MonitorAreaKey, Monitor.Area);
    end;
  Ini.WriteInteger(FForm.Name, 'Left', R.Left);
  Ini.WriteInteger(FForm.Name, 'Top', R.Top);
  Ini.WriteInteger(FForm.Name, 'Width', R.Right - R.Left);
  Ini.WriteInteger(FForm.Name, 'Height', R.Bottom - R.Top);
  if (Placement.showCmd = SW_SHOWMAXIMIZED) or (Placement.showCmd = SW_SHOWMINIMIZED) and
    (Placement.flags and WPF_RESTORETOMAXIMIZED <> 0) then
    Ini.WriteInteger(FForm.Name, 'ShowCmd', SW_SHOWMAXIMIZED)
  else
    Ini.WriteInteger(FForm.Name, 'ShowCmd', SW_SHOWNORMAL);
end;

{$IF not Declared(TTaskDialogConfig)}
// Windows' task dialog, for a CommCtrl without it (Delphi 7's own; D7 Studio's and RAD Studio's have it)
type
  LONG_PTR = Longint;

  TTaskDialogButton = packed record
    nButtonID: Integer;
    pszButtonText: PWideChar;
  end;

  TTaskDialogConfig = packed record
    cbSize: UINT;
    hwndParent: HWND;
    hInstance: HINST;
    dwFlags, dwCommonButtons: DWORD;
    pszWindowTitle, pszMainIcon, pszMainInstruction, pszContent: PWideChar;
    cButtons: UINT;
    pButtons: Pointer;
    nDefaultButton: Integer;
    cRadioButtons: UINT;
    pRadioButtons: Pointer;
    nDefaultRadioButton: Integer;
    pszVerificationText, pszExpandedInformation, pszExpandedControlText, pszCollapsedControlText, pszFooterIcon,
      pszFooter: PWideChar;
    pfCallback: function(Wnd: HWND; Msg: UINT; WParam: WPARAM; LParam: LPARAM; Data: LONG_PTR): HRESULT; stdcall;
    lpCallbackData: LONG_PTR;
    cxWidth: UINT;
  end;

const
  TDF_ALLOW_DIALOG_CANCELLATION = $0008;
  TDF_CALLBACK_TIMER = $0800;
  TDF_POSITION_RELATIVE_TO_WINDOW = $1000;
  TDN_CREATED = 0;
  TDN_BUTTON_CLICKED = 2;
  TDN_TIMER = 4;
  TDM_CLICK_BUTTON = $0400 + 102; // WM_USER + 102
  TD_WARNING_ICON = PWideChar($FFFF);
  TD_ERROR_ICON = PWideChar($FFFE);
  TD_INFORMATION_ICON = PWideChar($FFFD);

// Asked for as it is called: a comctl32 without it (a program without the manifest) would keep the program from starting
function TaskDialogIndirect(const Config: TTaskDialogConfig; Button, Radio: PInteger; Checked: PBOOL): HRESULT;
var
  Show: function(const Config: TTaskDialogConfig; Button, Radio: PInteger; Checked: PBOOL): HRESULT; stdcall;
begin
  @Show := LfsDllFunction(comctl32, 'TaskDialogIndirect');
  if Assigned(Show) then Result := Show(Config, Button, Radio, Checked) else Result := E_NOTIMPL;
end;
{$IFEND}

const
  LinkButton = 100; // the ID of mbHelp: no result of a box

// What Windows tells of a box of ShowBox
function BoxCallback(Wnd: HWND; Msg: UINT; WParam: WPARAM; LParam: LPARAM; Data: LONG_PTR): HRESULT; stdcall;
var
  Box: PBox;
begin
  Result := S_OK;
  Box := PBox(Data);
  case Msg of
    // Windows puts it only near its owner
    TDN_CREATED: LfsCenterWindow(Wnd, GetWindow(Wnd, GW_OWNER));
    TDN_BUTTON_CLICKED:
      if WParam = LinkButton then
        begin
          OpenLink(Box^.Link);
          Result := S_FALSE; // the box stays
        end;
    TDN_TIMER:
      if Assigned(Box^.Condition) and not Box^.Met and not Box^.Asking then
        begin
          Box^.Asking := true;
          Box^.Met := Box^.Condition;
          Box^.Asking := false;
          if Box^.Met then SendMessage(Wnd, TDM_CLICK_BUTTON, IDCANCEL, 0);
        end;
  end;
end;

// The box MessageDlg shows, which names no buttons, with these: Captions of Buttons in the order of TMsgDlgBtn
function ShowBox(const Text: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons; const Captions: array of string;
  Default: Integer; var Box: TBox): Integer;
const
  Titles: array[mtWarning..mtConfirmation] of PResStringRec = (@SMsgDlgWarning, @SMsgDlgError, @SMsgDlgInformation,
    @SMsgDlgConfirm);
  Question = 32514; // IDI_QUESTION
var
  Config: TTaskDialogConfig;
  Items: array[0..3] of TTaskDialogButton;
  Names: array[0..3] of WideString;
  Title, Content: WideString;
  Button: TMsgDlgBtn;
  Count: Integer;
  Before: HWND;
  Others: {$IFDEF UNICODE} TTaskWindowList {$ELSE} Pointer {$ENDIF};
  Mask: TFPUExceptionMask;
  Shown: HRESULT;
begin
  FillChar(Config, SizeOf(Config), 0);
  Config.cbSize := SizeOf(Config);
  Config.hwndParent := LfsActiveWindow;
  Config.dwFlags := TDF_ALLOW_DIALOG_CANCELLATION or TDF_POSITION_RELATIVE_TO_WINDOW or TDF_CALLBACK_TIMER;
  Title := LfsToWide(LoadResString(Titles[DlgType]));
  Content := LfsToWide(Text);
  Config.pszWindowTitle := PWideChar(Title);
  Config.pszContent := PWideChar(Content);
  case DlgType of
    mtWarning: Config.pszMainIcon := TD_WARNING_ICON;
    mtError: Config.pszMainIcon := TD_ERROR_ICON;
    mtInformation: Config.pszMainIcon := TD_INFORMATION_ICON;
  else
    Config.pszMainIcon := MakeIntResourceW(Question);
  end;
  Count := 0;
  for Button := Low(Button) to High(Button) do
    if (Button in Buttons) and (Count <= High(Captions)) then
      begin
        Names[Count] := LfsToWide(Captions[Count]);
        Items[Count].pszButtonText := PWideChar(Names[Count]);
        case Button of
          mbYes: Items[Count].nButtonID := mrYes;
          mbNo: Items[Count].nButtonID := mrNo;
          mbHelp: Items[Count].nButtonID := LinkButton;
        else
          Items[Count].nButtonID := mrCancel;
        end;
        if Count = Default then Config.nDefaultButton := Items[Count].nButtonID;
        Inc(Count);
      end;
  Config.cButtons := Count;
  Config.pButtons := @Items[0];
  Config.pfCallback := BoxCallback;
  Config.lpCallbackData := LONG_PTR(@Box);
  Result := mrCancel;
  Before := GetActiveWindow;
  Others := DisableTaskWindows(Config.hwndParent);
  // Windows' code divides by zero and the like without a thought
  Mask := SetExceptionMask([exInvalidOp, exDenormalized, exZeroDivide, exOverflow, exUnderflow, exPrecision]);
  try
    Shown := TaskDialogIndirect(Config, @Result, nil, nil);
  finally
    SetExceptionMask(Mask);
    EnableTaskWindows(Others);
    SetActiveWindow(Before);
  end;
  // No such box, as without Windows' newer controls: MessageDlg has one of its own then
  if Failed(Shown) then Result := MessageDlg(Text, DlgType, Buttons, 0);
end;

function Ask(const Text: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons): Integer;
begin
  Result := MessageDlg(Text, DlgType, Buttons, 0);
end;

function Ask(const Text: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons;
  const Captions: array of string; Default: Integer; const Link: string): Integer;
var
  Box: TBox;
begin
  FillChar(Box, SizeOf(Box), 0);
  Box.Link := Link;
  Result := ShowBox(Text, DlgType, Buttons, Captions, Default, Box);
end;

function WaitUntil(const Text: string; Condition: TCondition): boolean;
var
  Box: TBox;
begin
  FillChar(Box, SizeOf(Box), 0);
  Box.Condition := Condition;
  ShowBox(Text, mtInformation, [mbCancel], ['Cancel'], 0, Box);
  Result := Box.Met;
end;

// An error nothing else tells of; LfsUI Studio has it in its messages
class procedure TBoxes.ShowError(Sender: TObject; E: Exception);
begin
  Ask(E.Message, mtError, [mbOK]);
end;

function MayDrop(const Name: string; Save: TSaveDocument): boolean;
begin
  case Ask(Format('Save the changes to %s?', [Name]), mtConfirmation, [mbYes, mbNo, mbCancel]) of
    mrYes: Result := Save(false);
    mrNo: Result := true;
  else
    Result := false;
  end;
end;

function AskNewName(const Name: string; out NewName: string): boolean;
var
  Value: string;
begin
  Value := Name;
  Result := LfsInputText('Rename ' + Name, Value);
  NewName := Trim(Value);
  Result := Result and (NewName <> '') and (NewName <> Name);
end;

function SetRow(List: TListView; Index: Integer; const Cells: array of string): TListItem;
var
  i: Integer;
begin
  if Index < List.Items.Count then Result := List.Items[Index] else Result := List.Items.Add;
  if Result.Caption <> Cells[0] then Result.Caption := Cells[0];
  for i := 0 to High(Cells) - 1 do
    begin
      if i = Result.SubItems.Count then Result.SubItems.Add('');
      if Result.SubItems[i] <> Cells[i + 1] then Result.SubItems[i] := Cells[i + 1];
    end;
end;

procedure CutRows(List: TListView; Count: Integer);
begin
  while List.Items.Count > Count do List.Items.Delete(List.Items.Count - 1);
end;

procedure MakeRowsMovable(List: TListView; OnMove: TMoveRow);
var
  Mover: TRowMover;
begin
  Mover := TRowMover.Create(List);
  Mover.FList := List;
  Mover.FOnMove := OnMove;
  Mover.FOnDown := List.OnMouseDown;
  List.OnMouseDown := Mover.MouseDown;
  List.OnMouseMove := Mover.MouseMove;
  List.OnMouseUp := Mover.MouseUp;
end;

// The list view has selected the row already
procedure TRowMover.MouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FDragging := false;
  if Assigned(FOnDown) then FOnDown(Sender, Button, Shift, X, Y);
  FDragging := (Button = mbLeft) and not (ssDouble in Shift) and not (htOnStateIcon in FList.GetHitTestInfoAt(X, Y)) and
    Assigned(FList.Selected) and (FList.GetItemAt(X, Y) = FList.Selected);
end;

// The button let go outside the list is seen as the mouse comes back
procedure TRowMover.MouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  Item: TListItem;
  Place, Beyond: Integer;
begin
  FDragging := FDragging and (ssLeft in Shift) and Assigned(FList.Selected);
  if FDragging then FList.Cursor := crDrag else FList.Cursor := crDefault;
  if not FDragging then exit;
  Item := FList.GetItemAt(X, Y);
  if (Item = nil) or Item.Selected then exit;
  Place := Item.Index;
  if Place > FList.Selected.Index then Beyond := Place + 1 else Beyond := Place - 1;
  FOnMove(FList.Selected.Index, Place);
  Item.Selected := true;
  Item.Focused := true;
  if (Beyond >= 0) and (Beyond < FList.Items.Count) then FList.Items[Beyond].MakeVisible(false);
end;

procedure TRowMover.MouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  MouseMove(Sender, Shift, X, Y);
end;

function RenameValue(Values: TStrings; const Name, NewName: string): boolean;
var
  Problem: string;
  i: Integer;
begin
  Problem := '';
  // A set: action, a list of actions and a placeholder end at these
  for i := 1 to Length(NewName) do
    if LfsCharIn(NewName[i], ['=', ';', '{', '}']) then Problem := 'A value''s name has no = ; { or } in it.';
  if not SameText(NewName, Name) and (Values.IndexOfName(NewName) >= 0) then
    Problem := Format('There is a value %s already.', [NewName]);
  Result := Problem = '';
  i := Values.IndexOfName(Name);
  if not Result then Ask(Problem, mtWarning, [mbOK])
  else if i >= 0 then Values[i] := NewName + '=' + Values.ValueFromIndex[i];
end;

initialization
  Application.OnException := TBoxes.ShowError;
  ThemeProblems := ThemeUi_AddThemes(ExtractFilePath(ParamStr(0)) + 'Themes');
  ThemeUi_SetTint(TintedPanes);
  if not ThemeUi_UseTheme(ChosenTheme) then ThemeUi_UseTheme(FirstTheme);

end.
