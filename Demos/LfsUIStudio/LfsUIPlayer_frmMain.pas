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

unit LfsUIPlayer_frmMain;

// LfsUI Player: a recording of LfsUI Runner looked at, without LFS and without running a script. LfsGamePlayer1 shows
// it, the others are linked to it: the timeline, the moments (TLfsMomentList), the screen a driver had (TLfsScreenView),
// and by its game and race the race map. The box on the tool bar, or a click on a car, chooses the driver; the field over
// the moments looks for a text in them. A contact has the map show the ways of its cars, close
// (LfsGamePlayer1Contact). Tools > Options has the rows of the timeline (LfsUIPlayer_frmOptions), Tools > Theme the
// theme of all the programs.
// LfsUIPlayer.exe [recording]

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls, ExtCtrls, ActnList, ComCtrls,
  ToolWin, ImgList, Menus, Math, Contnrs, IniFiles, LfsTypes, LfsClock, LfsSocket, LfsGame, LfsRace, LfsRaceMap, LfsDialogs, LfsUIRecording,
  LfsGamePlayer, LfsTimeline, LfsScreenView, LfsUIRelease, LfsUI_Common, LfsUIStudio_frmAbout,
  LfsCanvas, InSim, LfsOutSim, LfsUILayout, LfsUIDraw, LfsControls, LfsSplitPanel, ThemeUi;

type
  TfrmPlayer = class(TForm)
    ToolBar1: TToolBar;
    tbOpen: TToolButton;
    ToolButton1: TToolButton;
    tbPrevious: TToolButton;
    tbPlay: TToolButton;
    tbNext: TToolButton;
    ToolButton2: TToolButton;
    tbSlower: TToolButton;
    tbFaster: TToolButton;
    StatusBar1: TStatusBar;
    pnlAll: TLfsSplitPanel;
    LfsRace1: TLfsRace;
    LfsGamePlayer1: TLfsGamePlayer;
    MainMenu1: TMainMenu;
    mnuFile: TMenuItem;
    mnuOpen: TMenuItem;
    mnuRecent: TMenuItem;
    N6: TMenuItem;
    mnuClearRecent: TMenuItem;
    mnuRecordings: TMenuItem;
    N1: TMenuItem;
    mnuExit: TMenuItem;
    mnuPlay: TMenuItem;
    mnuPlayPause: TMenuItem;
    mnuSlower: TMenuItem;
    mnuFaster: TMenuItem;
    N2: TMenuItem;
    mnuPrevious: TMenuItem;
    mnuNext: TMenuItem;
    mnuPreviousRace: TMenuItem;
    mnuNextRace: TMenuItem;
    mnuBack: TMenuItem;
    mnuOn: TMenuItem;
    N3: TMenuItem;
    mnuFind: TMenuItem;
    mnuCopyLink: TMenuItem;
    mnuTools: TMenuItem;
    mnuOptions: TMenuItem;
    N10: TMenuItem;
    mnuTheme: TMenuItem;
    mnuHelp: TMenuItem;
    mnuReadme: TMenuItem;
    N4: TMenuItem;
    mnuAbout: TMenuItem;
    ActionList1: TActionList;
    actOpen: TAction;
    actRecordings: TAction;
    actClearRecent: TAction;
    actExit: TAction;
    actPlay: TAction;
    actSlower: TAction;
    actFaster: TAction;
    actPrevious: TAction;
    actNext: TAction;
    actPreviousRace: TAction;
    actNextRace: TAction;
    actBack: TAction;
    actOn: TAction;
    actFind: TAction;
    actCopyLink: TAction;
    actOptions: TAction;
    actReadme: TAction;
    actAbout: TAction;
    pmContact: TPopupMenu;
    miCopyLink: TMenuItem;
    pmRecent: TPopupMenu;
    N5: TMenuItem;
    miClearRecent: TMenuItem;
    ImageList1: TImageList;
    ImageListDisabled: TImageList;
    OpenDialog1: TOpenDialog;
    pnlMoments: TLfsSplitPanel;
    pnlFind: TPanel;
    edFind: TEdit;
    lstMoments: TLfsMomentList;
    Panel2: TLfsSplitPanel;
    LfsTimeline1: TLfsTimeline;
    N7: TMenuItem;
    N8: TMenuItem;
    N9: TMenuItem;
    cbWatched: TComboBox;
    Panel3: TLfsSplitPanel;
    pnlMap: TLfsSplitPanel;
    pnlScreen: TLfsSplitPanel;
    pnlTimeline: TLfsSplitPanel;
    LfsScreenView1: TLfsScreenView;
    LfsRaceMap1: TLfsRaceMap;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure actOpenExecute(Sender: TObject);
    procedure actRecordingsExecute(Sender: TObject);
    procedure actClearRecentExecute(Sender: TObject);
    procedure actExitExecute(Sender: TObject);
    procedure actPlayExecute(Sender: TObject);
    procedure actPreviousExecute(Sender: TObject);
    procedure actNextExecute(Sender: TObject);
    procedure actPreviousRaceExecute(Sender: TObject);
    procedure actNextRaceExecute(Sender: TObject);
    procedure actStepExecute(Sender: TObject);
    procedure actFindExecute(Sender: TObject);
    procedure actCopyLinkExecute(Sender: TObject);
    procedure actOptionsExecute(Sender: TObject);
    procedure actReadmeExecute(Sender: TObject);
    procedure actAboutExecute(Sender: TObject);
    procedure actSpeedExecute(Sender: TObject);
    procedure edFindChange(Sender: TObject);
    procedure edFindEnter(Sender: TObject);
    procedure edFindExit(Sender: TObject);
    procedure edFindKeyPress(Sender: TObject; var Key: Char);
    procedure LfsRaceMap1PointClick(Map: TLfsRaceMap; MapPoint: PLfsRaceMapPoint);
    procedure LfsGamePlayer1Change(Sender: TObject);
    procedure cbWatchedDropDown(Sender: TObject);
    procedure cbWatchedChange(Sender: TObject);
    procedure cbWatchedDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure LfsGamePlayer1Time(Sender: TObject);
    procedure LfsGamePlayer1Contact(Sender: TObject);
  private
    FWatched: string; // the one cbWatched shows
    FRecordings: string; // the folder where the runners put them
    FLayout: TWindowLayout;
    FRecent: TRecentFiles;
    procedure LoadSettings;
    procedure SaveSettings;
    procedure OpenRecording(const FileName: string);
    procedure SwitchKeys(Value: boolean);
    procedure ListDrivers;
    procedure ShowWatched;
    function SpeedIndex: Integer;
    function RaceText: string;
    procedure ApplyTheme(const Theme: string; Options: TThemeOptions; RequiresRestart: Boolean);
  end;

var
  frmPlayer: TfrmPlayer;

implementation

uses
  Clipbrd, LfsUIPlayer_frmOptions;

{$R *.dfm}

const
  // The status bar's panels
  PanelTime = 0;
  PanelProjects = 1;

  // Images of ImageList1
  PlayImage = 2;
  PauseImage = 4;
  DriverImage = 11;

  Speeds: array[0..8] of Double = (0.25, LfsContactSpeed, 1, 2, 5, 10, 30, 60, 300);
  StepTime = 10 * LfsTicks; // of Back and On

procedure TfrmPlayer.FormCreate(Sender: TObject);
const
  EM_SETCUEBANNER = $1501;
  Hint: WideString = 'Find a driver, a command, a text';
begin
  FLayout := TWindowLayout.Create(Self, ['MomentsWidth', 'PicturesHeight', 'MapWidth'],
    [pnlMoments, Panel3, pnlMap]);
  LoadSettings;
  FRecordings := LfsUIRecordingsIn(RecordingsFolder);
  FRecent := TRecentFiles.Create(Self, mnuRecent, pmRecent, OpenRecording);
  FRecent.Keep;
  // Grey while the field is empty
  SendMessage(edFind.Handle, EM_SETCUEBANNER, 1, LPARAM(PWideChar(Hint)));
  edFind.DoubleBuffered := true;
  ReadThemedMessages(Self, true);
  ThemeUi_FillMenu(mnuTheme, ApplyTheme, [toTinted, toMessageDialogs]);
end;

// A choice in Tools > Theme; the player starts again with the recording that is open. Its settings are written as it
// closes, before that
procedure TfrmPlayer.ApplyTheme(const Theme: string; Options: TThemeOptions; RequiresRestart: Boolean);
begin
  KeepTheme(Theme, Options);
  if not RequiresRestart or not WantsRestart('') then exit;
  Close;
  OpenLink(ParamStr(0), iif(LfsGamePlayer1.FileName = '', '', '"' + LfsGamePlayer1.FileName + '"'));
end;

// The recording of the command line; a name=value there is none
procedure TfrmPlayer.FormShow(Sender: TObject);
var
  i: Integer;
begin
  LfsGamePlayer1Change(nil);
  for i := 1 to ParamCount do
    if Pos('=', ParamStr(i)) = 0 then
      begin
        OpenRecording(ExpandFileName(ParamStr(i)));
        exit;
      end;
end;

procedure TfrmPlayer.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  SaveSettings;
end;

{ Settings }

const
  // Kinds of moments, each by its name: those that are shown, and those the timeline has a row for
  ShownSection = 'Moments';
  RowsSection = 'Rows';

// A kind the file does not have yet is as in Default
function ReadKinds(Ini: TCustomIniFile; const Section: string; Default: TLfsMomentKinds): TLfsMomentKinds;
var
  Kind: TLfsMomentKind;
begin
  Result := [];
  for Kind := Low(Kind) to High(Kind) do
    if Ini.ReadBool(Section, LfsMomentNames[Kind], Kind in Default) then Include(Result, Kind);
end;

procedure WriteKinds(Ini: TCustomIniFile; const Section: string; Kinds: TLfsMomentKinds);
var
  Kind: TLfsMomentKind;
begin
  for Kind := Low(Kind) to High(Kind) do
    Ini.WriteBool(Section, LfsMomentNames[Kind], Kind in Kinds);
end;

procedure TfrmPlayer.LoadSettings;
var
  Ini: TIniFile;
begin
  Ini := SettingsFile;
  try
    FLayout.Read(Ini);
    LfsTimeline1.Rows := ReadKinds(Ini, RowsSection, LfsTimeline1.Rows);
    LfsGamePlayer1.Kinds := ReadKinds(Ini, ShownSection, LfsGamePlayer1.Kinds);
  finally
    Ini.Free;
  end;
end;

procedure TfrmPlayer.SaveSettings;
var
  Ini: TIniFile;
begin
  Ini := SettingsFile;
  try
    FLayout.Write(Ini);
    WriteKinds(Ini, RowsSection, LfsTimeline1.Rows);
    WriteKinds(Ini, ShownSection, LfsGamePlayer1.Kinds);
  finally
    Ini.Free;
  end;
end;

{ A recording }

// At its last race: a file has the whole day
procedure TfrmPlayer.OpenRecording(const FileName: string);
begin
  edFind.Text := '';
  Screen.Cursor := crHourGlass;
  try
    try
      LfsGamePlayer1.Open(FileName);
      with LfsGamePlayer1 do
        if Races.Count > 0 then ShowRace(TLfsRecordedRace(Races[Races.Count - 1]));
    finally
      Screen.Cursor := crDefault;
    end;
  except
    on E: Exception do
      begin
        FRecent.Remove(FileName);
        Ask(Format('%s cannot be opened.'#13#10#13#10'%s', [FileName, E.Message]), mtError, [mbOK]);
        exit;
      end;
  end;
  FRecent.Add(FileName);
  if LfsGamePlayer1.Problem <> '' then
    Ask('The recording is damaged: it is shown as far as it goes.', mtWarning, [mbOK]);
end;

// The recording that is open, or none, in the caption and the status bar
procedure TfrmPlayer.LfsGamePlayer1Change(Sender: TObject);
var
  Document, Named: string;
  i: Integer;
begin
  Document := '';
  Named := '';
  if LfsGamePlayer1.FileName <> '' then
    begin
      Document := Format('%s, %s - %s', [LfsGamePlayer1.Server, FormatDateTime('yyyy-mm-dd hh:nn',
        LfsGamePlayer1.Date(LfsGamePlayer1.First)), FormatDateTime('hh:nn', LfsGamePlayer1.Date(LfsGamePlayer1.Last))]);
      for i := 0 to LfsGamePlayer1.Projects.Count - 1 do
        Named := Named + ', ' + LfsGamePlayer1.Projects[i];
      Named := Format('Recorded with %s: %s', [LfsGamePlayer1.Made, Copy(Named, 3, MaxInt)]);
      LfsRaceMap1.Caption := 'No car is on the track';
    end
  else
    LfsRaceMap1.Caption := 'Open a recording';
  SetProgramCaption(Self, Document);
  StatusBar1.Panels[PanelProjects].Text := Named;
  LfsGamePlayer1Time(nil);
end;

procedure TfrmPlayer.LfsGamePlayer1Time(Sender: TObject);

  function Long(const Ticks: Int64): string;
  begin
    Result := FormatDateTime('h:nn:ss', Ticks / LfsTicks / SecsPerDay);
  end;

var
  Text: string;
begin
  Text := '';
  with LfsGamePlayer1 do
    if FileName <> '' then
      Text := Format('%s    %s of %s    %gx    %s', [FormatDateTime('hh:nn:ss', Date(Now)), Long(Now - First),
        Long(Last - First), Speed, RaceText]);
  if StatusBar1.Panels[PanelTime].Text <> Text then StatusBar1.Panels[PanelTime].Text := Text;
  ShowWatched;
  if LfsGamePlayer1.Playing = (actPlay.ImageIndex = PauseImage) then exit;
  if LfsGamePlayer1.Playing then
    begin
      actPlay.ImageIndex := PauseImage;
      actPlay.Caption := '&Pause';
    end
  else
    begin
      actPlay.ImageIndex := PlayImage;
      actPlay.Caption := '&Play';
    end;
end;

// The race at the time shown: the track, the lap of the first, how many cars
function TfrmPlayer.RaceText: string;
var
  Driver: PLfsDriver;
  Racing: TLfsRecordedRace;
  Slot, Cars, Lap: Integer;
begin
  Result := LfsRace1.Track;
  Slot := 0;
  Cars := 0;
  Lap := 0;
  while LfsRace1.NextReady(Slot, Driver) do
    begin
      Inc(Cars);
      Lap := Max(Lap, Driver.Info.Lap);
    end;
  Racing := LfsGamePlayer1.RaceAt(LfsGamePlayer1.Now);
  if Assigned(Racing) then
    if (Racing.Laps > 0) and (Lap > 0) then
      Result := Format('%s, lap %d of %d', [Result, Min(Lap, Racing.Laps), Racing.Laps])
    else
      Result := Format('%s, %s', [Result, LowerCase(Racing.Text)]);
  if Cars = 1 then Result := Result + ', 1 car' else if Cars > 1 then Result := Format('%s, %d cars', [Result, Cars]);
end;

// In the box: those there are at the time shown, and the one looked at, who may be away
procedure TfrmPlayer.ListDrivers;
begin
  LfsGamePlayer1.GetDrivers(cbWatched.Items);
  if (FWatched <> '') and (cbWatched.Items.IndexOf(FWatched) < 0) then cbWatched.Items.Insert(0, FWatched);
  cbWatched.ItemIndex := cbWatched.Items.IndexOf(FWatched);
end;

// The driver looked at, chosen by the text looked for too
procedure TfrmPlayer.ShowWatched;
begin
  if FWatched = LfsGamePlayer1.Watched then exit;
  FWatched := LfsGamePlayer1.Watched;
  ListDrivers;
end;

// Others came and went meanwhile
procedure TfrmPlayer.cbWatchedDropDown(Sender: TObject);
begin
  ListDrivers;
end;

procedure TfrmPlayer.cbWatchedChange(Sender: TObject);
begin
  if cbWatched.ItemIndex < 0 then exit;
  LfsGamePlayer1.Watched := cbWatched.Items[cbWatched.ItemIndex];
  lstMoments.SetFocus;
end;

// The box itself is never drawn as selected, only a row of its list
procedure TfrmPlayer.cbWatchedDrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
const
  Gap = 4; // pixels before the image, and behind it
var
  Images: TImageList;
  Whole: TRect;
begin
  Whole := Rect;
  if odComboBoxEdit in State then
    begin
      cbWatched.Canvas.Brush.Color := cbWatched.Color;
      if cbWatched.Enabled then cbWatched.Canvas.Font.Color := clWindowText else cbWatched.Canvas.Font.Color := clGrayText;
    end;
  cbWatched.Canvas.FillRect(Rect);
  if Index < 0 then exit;
  if cbWatched.Enabled then Images := ImageList1 else Images := ImageListDisabled;
  Inc(Rect.Left, Gap);
  Images.Draw(cbWatched.Canvas, Rect.Left, (Rect.Top + Rect.Bottom - Images.Height) div 2, DriverImage);
  Inc(Rect.Left, Images.Width + Gap);
  LfsDrawRowText(cbWatched.Canvas, cbWatched.Items[Index], Rect);
  // Without the focus frame: the VCL draws it after this, and a second time takes it away
  if State * [odFocused, odComboBoxEdit] = [odFocused, odComboBoxEdit] then DrawFocusRect(cbWatched.Canvas.Handle, Whole);
end;

procedure TfrmPlayer.actOpenExecute(Sender: TObject);
begin
  // The program's own without one: nothing was recorded yet
  LfsDialogFolder(OpenDialog1, iif(DirectoryExists(FRecordings), FRecordings, ''));
  if LfsExecute(OpenDialog1) then OpenRecording(OpenDialog1.FileName);
end;

procedure TfrmPlayer.actRecordingsExecute(Sender: TObject);
begin
  OpenLink(FRecordings);
end;

procedure TfrmPlayer.actClearRecentExecute(Sender: TObject);
begin
  FRecent.Clear;
end;

{ The text looked for }

procedure TfrmPlayer.edFindChange(Sender: TObject);
begin
  LfsGamePlayer1.Find := edFind.Text;
end;

// What is typed belongs to the field: Space and the arrows are actions elsewhere
procedure TfrmPlayer.edFindEnter(Sender: TObject);
begin
  SwitchKeys(false);
end;

procedure TfrmPlayer.edFindExit(Sender: TObject);
begin
  SwitchKeys(true);
end;

// An action without its key has it in its Tag
procedure TfrmPlayer.SwitchKeys(Value: boolean);
var
  Action: TAction;
  i: Integer;
begin
  for i := 0 to ActionList1.ActionCount - 1 do
    begin
      Action := TAction(ActionList1[i]);
      if (Action.Category <> 'Play') or ((Action.Tag = 0) = Value) then continue;
      if Value then
        begin
          Action.ShortCut := Action.Tag;
          Action.Tag := 0;
        end
      else
        begin
          Action.Tag := Action.ShortCut;
          Action.ShortCut := 0;
        end;
    end;
end;

procedure TfrmPlayer.edFindKeyPress(Sender: TObject; var Key: Char);
begin
  if not LfsCharIn(Key, [#13, #27]) then exit;
  if Key = #27 then edFind.Text := '';
  Key := #0;
  lstMoments.SetFocus;
end;

procedure TfrmPlayer.actFindExecute(Sender: TObject);
begin
  edFind.SetFocus;
  edFind.SelectAll;
end;

procedure TfrmPlayer.LfsRaceMap1PointClick(Map: TLfsRaceMap; MapPoint: PLfsRaceMapPoint);
begin
  LfsGamePlayer1.Watched := LfsColorless(LfsStr(LfsRace1.Player(MapPoint.PLID).PName));
end;

{ The time }

procedure TfrmPlayer.actPlayExecute(Sender: TObject);
begin
  LfsGamePlayer1.Playing := not LfsGamePlayer1.Playing;
end;

procedure TfrmPlayer.actPreviousExecute(Sender: TObject);
begin
  LfsGamePlayer1.GoPrevious;
end;

procedure TfrmPlayer.actNextExecute(Sender: TObject);
begin
  LfsGamePlayer1.GoNext;
end;

procedure TfrmPlayer.actPreviousRaceExecute(Sender: TObject);
begin
  LfsGamePlayer1.GoPreviousRace;
end;

procedure TfrmPlayer.actNextRaceExecute(Sender: TObject);
begin
  LfsGamePlayer1.GoNextRace;
end;

// Back and On
procedure TfrmPlayer.actStepExecute(Sender: TObject);
begin
  if Sender = actBack then
    LfsGamePlayer1.MoveTo(LfsGamePlayer1.Now - StepTime)
  else
    LfsGamePlayer1.MoveTo(LfsGamePlayer1.Now + StepTime);
end;

// Of Speeds; a contact has one of its own
function TfrmPlayer.SpeedIndex: Integer;
begin
  Result := High(Speeds);
  while (Result > 0) and (Speeds[Result] > LfsGamePlayer1.Speed) do Dec(Result);
end;

// Slower and Faster: the next one
procedure TfrmPlayer.actSpeedExecute(Sender: TObject);
begin
  if Sender = actSlower then
    LfsGamePlayer1.Speed := Speeds[Max(SpeedIndex - 1, 0)]
  else
    LfsGamePlayer1.Speed := Speeds[Min(SpeedIndex + 1, High(Speeds))];
  LfsGamePlayer1Time(nil);
end;

{ A contact }

// The ways of its cars, each in a colour, and the map as close as they were to each other
procedure TfrmPlayer.LfsGamePlayer1Contact(Sender: TObject);
const
  Colors: array[0..1] of TColor = ($001E69E6, $00C4823B);
  Sizes: array[0..1] of Integer = (6, 2); // of the lines, both seen where they lie on each other
  Near = LfsTicks div 2; // of the ways this long before and after it is in view ...
  Around = 6; // ... with so many metres round it
var
  Area: TLfsRect;
  Any: boolean;
  i, j: Integer;
begin
  // Its status bar can tell of a link to the contact before
  LfsGamePlayer1Change(nil);
  LfsRaceMap1.ClearPaths;
  // The way of the car in view would be a third line
  LfsRaceMap1.ShowTraces := LfsGamePlayer1.Contact = nil;
  Any := false;
  for i := 0 to LfsGamePlayer1.PathCount - 1 do
    with LfsGamePlayer1.Paths[i] do
      begin
        LfsRaceMap1.AddPath(PLID, Name, Points, Heights, Colors[i], Sizes[i]);
        for j := 0 to High(Points) do
          if Abs(At[j] - LfsGamePlayer1.ContactAt) <= Near then
            begin
              if not Any then Area := LfsRect(Points[j].X, Points[j].Y, Points[j].X, Points[j].Y);
              Any := true;
              Area.Left := Min(Area.Left, Points[j].X);
              Area.Right := Max(Area.Right, Points[j].X);
              Area.Top := Min(Area.Top, Points[j].Y);
              Area.Bottom := Max(Area.Bottom, Points[j].Y);
            end;
      end;
  if Any then
    LfsRaceMap1.FitTo(LfsRect(Area.Left - Around, Area.Top - Around, Area.Right + Around, Area.Bottom + Around))
  else
    LfsRaceMap1.FitToWindow;
end;

// Told in the status bar, not in a box each time
procedure TfrmPlayer.actCopyLinkExecute(Sender: TObject);
var
  Link: string;
begin
  Link := LfsGamePlayer1.ContactLink;
  if Link = '' then
    begin
      Ask('There is no link for this contact: LFS did not tell where the car was at that moment.', mtInformation, [mbOK]);
      exit;
    end;
  Clipboard.AsText := Link;
  StatusBar1.Panels[PanelProjects].Text := 'The link is copied. Whoever has it sees this contact and its drivers'' names';
end;

{ The rest }

procedure TfrmPlayer.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
var
  Any: boolean;
begin
  Any := LfsGamePlayer1.FileName <> '';
  actPlay.Enabled := Any;
  actSlower.Enabled := Any and (SpeedIndex > 0);
  actFaster.Enabled := Any and (SpeedIndex < High(Speeds));
  cbWatched.Enabled := Any;
  actPrevious.Enabled := Any;
  actNext.Enabled := Any;
  actPreviousRace.Enabled := LfsGamePlayer1.Races.Count > 0;
  actNextRace.Enabled := LfsGamePlayer1.Races.Count > 0;
  actBack.Enabled := Any;
  actOn.Enabled := Any;
  actFind.Enabled := Any;
  actCopyLink.Enabled := Assigned(LfsGamePlayer1.Contact);
  actRecordings.Enabled := DirectoryExists(FRecordings);
  actClearRecent.Enabled := FRecent.Files.Count > 0;
end;

procedure TfrmPlayer.actOptionsExecute(Sender: TObject);
begin
  EditOptions(LfsTimeline1);
end;

procedure TfrmPlayer.actReadmeExecute(Sender: TObject);
begin
  OpenHelp;
end;

procedure TfrmPlayer.actAboutExecute(Sender: TObject);
begin
  frmAbout.ShowModal;
end;

procedure TfrmPlayer.actExitExecute(Sender: TObject);
begin
  Close;
end;

end.