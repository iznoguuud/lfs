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

unit LfsUIStudio_StartPage;

// The studio's start page, shown while no project is open: the logo, what the program is for (Subtitle), the actions
// (AddAction, the first one the main one), the recent projects (SetRecent: the name, its folder, when its file was
// changed), some examples (AddExample) with a link to all of them (ExamplesCaption, OnExamples), and links (AddLink).
// A click on a project or an example raises OnOpen with its file. It has three looks (Look), with the same on them:
// - The stripe: dark at the page's left, as the setup's, with the actions as buttons and the links at its bottom, the
//   examples under the list. A low window leaves out its title (Title, the subtitle), then the examples.
// - The band: dark across the page's top, with a race track and the logo's shift lights along its lower edge, the
//   actions as cards over that edge, the examples at the right of the list.
// - The light one: the same without a dark part, narrower, the lights a line over the cards, the examples plain rows.
// What differs is where things are (ArrangeStripe; ArrangeCards by CardLooks) and what is round them (PaintStripe,
// PaintCards).
// - When the list holds more projects than fit, it scrolls alone (a scroll bar at its right, the wheel over the page).
// - The dark part's shades are calculated for its size, once for each; the logos are bitmaps with their opacity
//   (LfsUIStudioStart.res, made by build.ps1).
// - All sizes here are px at 96 dpi; Px gives them for the DPI of the page's window. That is asked of Windows, not of
//   the form: Delphi 7's own VCL leaves the form, and the image list, as they are on a monitor with another DPI.

interface

uses
  Windows, Messages, Types, SysUtils, Classes, Graphics, Controls, Forms, StdCtrls, ImgList, ActnList, Menus, Math,
  LfsTypes;

type
  TStartPageLook = (slStripe, slBand, slLight);
  TStartPageOpenEvent = procedure(Sender: TObject; const FileName: string) of object;

  // What can be clicked
  TStartItemKind = (skAction, skLink, skRecent, skExample, skExamples);
  TStartItem = record
    Kind: TStartItemKind;
    Index: Integer; // among its kind's
    R: TRect;
  end;

  TStartAction = record
    Action: TCustomAction;
    Caption, Text: string;
    Image, DarkImage: Integer;
  end;

  TStartPage = class(TCustomControl)
  private
    FLook: TStartPageLook;
    FTitle: string;
    FSubtitle: string;
    FActions: array of TStartAction;
    FLinks: TStringList; // the captions, each with its action
    FRecent: TStringList; // the recent files
    FTimes: array of TDateTime; // when each was changed, 0 for unknown
    FExamples: TStringList; // file=text
    FExamplesCaption: string;
    FImages: TCustomImageList;
    FScroll: TScrollBar; // the Recent list's, shown while it holds more than fit
    FLogos: array[TStartPageLook] of TBitmap;
    FGround: TBitmap; // the dark part's shades
    FGroundLook: TStartPageLook; // whose they are
    // Where things are now (Arrange)
    FItems: array of TStartItem;
    FList: TRect; // the list's texts, its rows from its top on
    FExamplesAt: TPoint; // the examples' heading, 0, 0 without one
    FRight: Integer; // of all texts
    FLow: boolean; // the stripe has no room for its title
    FRows, FFirst: Integer; // the rows of the list that fit, the first one shown
    FHot: Integer; // the item under the mouse, -1 for none
    FFace: string; // the page's font: Segoe UI where there is one
    FDpi: Integer; // what the places are for
    FOnOpen: TStartPageOpenEvent;
    FOnExamples: TNotifyEvent;
    procedure SetLook(Value: TStartPageLook);
    function Px(Size: Integer): Integer;
    procedure AddItem(Kind: TStartItemKind; Index: Integer; const R: TRect);
    procedure AddRow(Kind: TStartItemKind; Count: Integer; const R: TRect; Gap: Integer);
    procedure AddLinks(X, Y, Room: Integer);
    procedure Arrange;
    procedure ArrangeCards;
    procedure ArrangeStripe;
    procedure ArrangeList(const Texts: TRect);
    procedure ReadTimes;
    procedure ScrollTo(First: Integer);
    procedure ScrollBarScroll(Sender: TObject; ScrollCode: TScrollCode; var ScrollPos: Integer);
    function ItemAt(X, Y: Integer): Integer;
    procedure SetHot(Value: Integer);
    procedure SetFont(Height: Integer; Color: TColor; const Weight: string = '');
    procedure SetTitleFont(Height: Integer; Hot: boolean);
    procedure Line(const Text: string; const R: TRect; Flags: UINT = DT_END_ELLIPSIS);
    procedure Words(const Text: string; const R: TRect);
    procedure Fill(const R: TRect; Color: TColor);
    procedure Box(const R: TRect; Fill, Edge: TColor; FillOpacity, EdgeOpacity: Single);
    procedure Shape(Path: Pointer; Fill, Edge: TColor; FillOpacity, EdgeOpacity, EdgeWidth: Single);
    procedure PaintGround(Width, Height: Integer);
    procedure DrawScaled(Source: TBitmap; const R: TRect);
    procedure DrawImage(X, Y, Index: Integer);
    procedure PaintLogo(X, Y: Integer; Room: Integer = 0);
    procedure PaintTrack;
    procedure PaintLights(Left, Top, Right: Integer);
    procedure PaintCards;
    procedure PaintStripe;
    procedure PaintCard(const Item: TStartItem; Hot: boolean);
    procedure PaintButton(const Item: TStartItem; Hot: boolean);
    procedure PaintRow(const Place: TRect; const Name, Text, Note: string; Hot: boolean; Ellipsis: UINT);
    procedure PaintRecent(const Item: TStartItem; Hot: boolean);
    procedure PaintExample(const Item: TStartItem; Hot: boolean);
    procedure PaintLink(const Text: string; const Item: TStartItem; Hot: boolean);
    procedure PaintBorder;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure CMShowingChanged(var Message: TMessage); message CM_SHOWINGCHANGED;
    procedure WMDpiChangedAfterParent(var Message: TMessage); message WM_DPICHANGED_AFTERPARENT;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // The wheel over the page is its own (the form gives it to the focused control otherwise)
    procedure MouseWheelHandler(var Message: TMessage); override;
    // Caption, what it does (Text, two lines at most: the cards have it) and its image of Images, on a dark
    // ground DarkImage; a click executes Action
    procedure AddAction(Action: TCustomAction; const Caption, Text: string; Image, DarkImage: Integer);
    procedure AddLink(Action: TCustomAction; const Caption: string);
    procedure AddExample(const FileName, Text: string);
    // The recent projects: these files, in their order
    procedure SetRecent(Files: TStrings);
    property Look: TStartPageLook read FLook write SetLook;
    property Images: TCustomImageList read FImages write FImages;
    property Title: string read FTitle write FTitle;
    property Subtitle: string read FSubtitle write FSubtitle;
    property ExamplesCaption: string read FExamplesCaption write FExamplesCaption;
    property OnOpen: TStartPageOpenEvent read FOnOpen write FOnOpen;
    property OnExamples: TNotifyEvent read FOnExamples write FOnExamples;
  end;

implementation

{$R LfsUIStudioStart.res}

uses
  Themes, CommCtrl, LfsControls, LfsGdiP, ThemeUi;

const
  BaseDpi = 96; // of all sizes here

  // Every look
  RowHeight = 46;
  RowEdge = 12; // of the box under the mouse, beyond the texts
  BarGap = 8; // between the list and its scroll bar
  LinkHeight = 24;
  Corner = 5;
  ImageSize = 16; // of the actions' images
  LogoScale = 2; // the logos' bitmaps are so many times larger than shown at 96 dpi
  ExampleGap = 12;

  // The looks with cards
  BandHeight = 146;
  LightsHeight = 3; // the shift lights', at the band's lower edge or over the cards
  Lights = 12;
  LightsGap = 3;
  LightsTop = 138; // of the light look
  CardsMargin = 48; // the least at both sides
  CardHeight = 78;
  CardGap = 16;
  FullCard = 240; // a narrower card has no image and no key
  ListBottom = 6; // the least below the list
  ColumnGap = 56; // from the list's texts to the examples
  LinksHeight = 70; // the two lines of links under the examples
  LinkGap = 20;

  // The stripe, from its top, and what is beside it
  StripeWidth = 290;
  StripeEdge = 24; // left and right of what is on it
  StripeLogoTop = 30;
  TitleTop = 164;
  StripeSubtitleTop = 200;
  ButtonsTop = 252;
  LowButtonsTop = 164; // in a low window, without the title
  ButtonHeight = 40;
  ButtonStep = 50;
  LinksBottom = 26; // from the page's bottom
  StripeMargin = 44; // the least at both sides of the texts, which are in the middle
  StripeMaxWidth = 860;
  StripeMinWidth = 160;
  StripeHeadingTop = 28;
  StripeListTop = 70;
  MinRows = 3; // the examples stay below so many, and are left out where less fit
  ExamplesHeight = 138; // from the line over them to the page's bottom
  HeadingGap = 14; // from that line to their heading
  ExamplesTop = 48; // from that line
  HighExample = 64; // an example's height
  MinExample = 150; // its least width

  // LfsUI's colours (the logo's, the setup's stripe)
  Teal = $008D9B0D;
  TealLight = $00B8CD22;
  TealText = $006F7A0A;
  OnDark = $00FAF2EE;
  OnDarkMuted = $00DBC5B9;
  OnDarkFaint = $00C8AD9F;
  Green = $007CE03B;
  Amber = $002EC6FF;
  Red = $005844FF;

type
  // A look with cards, its places from the page's top
  TCardLook = record
    MaxWidth: Integer; // of all on it; the rest is left at both sides
    LogoTop, SubtitleTop, SubtitleIndent: Integer;
    SubtitleColor: TColor;
    CardsTop, HeadingTop, ListTop, ExamplesTop: Integer;
    ExampleHeight, ExampleStep, ExampleEdge: Integer; // ExampleEdge: of its box beyond the column
  end;
  // A light on the dark part: around CX, CY, gone RX, RY from there (parts of its size), Most there
  TGlow = record
    CX, CY, RX, RY, Most: Single;
    Color: TColor;
  end;
  // The shade's direction, one long, and the lights over it
  TGround = record
    DirX, DirY: Single;
    Glows: array[0..1] of TGlow;
  end;

const
  CardLooks: array[slBand..slLight] of TCardLook = (
    (MaxWidth: 1160; LogoTop: 28; SubtitleTop: 80; SubtitleIndent: 4; SubtitleColor: OnDarkMuted;
     CardsTop: 118; HeadingTop: 218; ListTop: 250; ExamplesTop: 254;
     ExampleHeight: 52; ExampleStep: 60; ExampleEdge: 0),
    (MaxWidth: 806; LogoTop: 38; SubtitleTop: 100; SubtitleIndent: 0; SubtitleColor: clGrayText;
     CardsTop: 164; HeadingTop: 264; ListTop: 296; ExamplesTop: 296;
     ExampleHeight: RowHeight - 2; ExampleStep: RowHeight; ExampleEdge: RowEdge));
  Grounds: array[slStripe..slBand] of TGround = (
    (DirX: 0.375; DirY: 0.927; Glows: (
      (CX: 0.24; CY: 0; RX: 0.95; RY: 0.42; Most: 0.4; Color: $00CCA693),
      (CX: 0.5; CY: 1.04; RX: 0.9; RY: 0.34; Most: 0.3; Color: $00C2957F))),
    (DirX: 0.5; DirY: 0.866; Glows: (
      (CX: 0.12; CY: -0.1; RX: 0.6; RY: 1.2; Most: 0.33; Color: $00CCA693),
      (CX: 0; CY: 0; RX: 1; RY: 1; Most: 0; Color: 0))));
  LogoNames: array[TStartPageLook] of string = ('LFSUISTUDIOSTRIPE', 'LFSUISTUDIOBAND',
    'LFSUISTUDIOLIGHT');

constructor TStartPage.Create(AOwner: TComponent);
var
  ALook: TStartPageLook;
  Data: TResourceStream;
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := true;
  Color := clWindow;
  TabStop := true;
  FLinks := TStringList.Create;
  FExamples := TStringList.Create;
  FRecent := TStringList.Create;
  FGround := TBitmap.Create;
  for ALook := Low(ALook) to High(ALook) do
    begin
      FLogos[ALook] := TBitmap.Create;
      Data := TResourceStream.Create(HInstance, LogoNames[ALook], RT_RCDATA);
      try
        FLogos[ALook].LoadFromStream(Data);
      finally
        Data.Free;
      end;
    end;
  FHot := -1;
  FDpi := BaseDpi;
  if Screen.Fonts.IndexOf('Segoe UI') >= 0 then FFace := 'Segoe UI' else FFace := 'Tahoma';
  FScroll := TScrollBar.Create(Self);
  FScroll.Kind := sbVertical;
  // No 3D frame drawn round it by the page (TWinControl.PaintControls frames csFramed children: its light half is
  // lost on the white page, the shadow half looked cut off)
  FScroll.ControlStyle := FScroll.ControlStyle - [csFramed];
  FScroll.TabStop := false;
  FScroll.Visible := false;
  FScroll.OnScroll := ScrollBarScroll;
  FScroll.Parent := Self;
end;

// The scroll bar left out where the page is painted, or it flickers at each item the mouse goes over
procedure TStartPage.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style or WS_CLIPCHILDREN;
end;

destructor TStartPage.Destroy;
var
  ALook: TStartPageLook;
begin
  for ALook := Low(ALook) to High(ALook) do
    FLogos[ALook].Free;
  FGround.Free;
  FRecent.Free;
  FExamples.Free;
  FLinks.Free;
  inherited;
end;

procedure TStartPage.SetLook(Value: TStartPageLook);
begin
  if Value = FLook then exit;
  FLook := Value;
  ScrollTo(0);
end;

procedure TStartPage.AddAction(Action: TCustomAction; const Caption, Text: string; Image, DarkImage: Integer);
begin
  SetLength(FActions, Length(FActions) + 1);
  FActions[High(FActions)].Action := Action;
  FActions[High(FActions)].Caption := Caption;
  FActions[High(FActions)].Text := Text;
  FActions[High(FActions)].Image := Image;
  FActions[High(FActions)].DarkImage := DarkImage;
end;

procedure TStartPage.AddLink(Action: TCustomAction; const Caption: string);
begin
  FLinks.AddObject(Caption, Action);
end;

procedure TStartPage.AddExample(const FileName, Text: string);
begin
  FExamples.Add(FileName + '=' + Text);
end;

procedure TStartPage.SetRecent(Files: TStrings);
begin
  FRecent.Assign(Files);
  ReadTimes;
  ScrollTo(0);
end;

// Not of a file on another computer: one that is off would hold the page up
procedure TStartPage.ReadTimes;
var
  i: Integer;
begin
  SetLength(FTimes, FRecent.Count);
  for i := 0 to High(FTimes) do
    if GetDriveType(PChar(ExtractFileDrive(FRecent[i]) + '\')) in [DRIVE_FIXED, DRIVE_REMOVABLE, DRIVE_RAMDISK] then
      FTimes[i] := LfsFileTime(FRecent[i])
    else
      FTimes[i] := 0;
end;

// The files may have changed while a project was open
procedure TStartPage.CMShowingChanged(var Message: TMessage);
begin
  if Showing then ReadTimes;
  inherited;
end;

{ The places }

function TStartPage.Px(Size: Integer): Integer;
begin
  Result := ThemeUi_AtDpi(Size, FDpi);
end;

procedure TStartPage.AddItem(Kind: TStartItemKind; Index: Integer; const R: TRect);
begin
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)].Kind := Kind;
  FItems[High(FItems)].Index := Index;
  FItems[High(FItems)].R := R;
end;

// Count items side by side over all of R, their Index from 0; the last one has what the division left too
procedure TStartPage.AddRow(Kind: TStartItemKind; Count: Integer; const R: TRect; Gap: Integer);
var
  i, X, W: Integer;
begin
  W := (R.Right - R.Left - (Count - 1) * Gap) div Max(1, Count);
  for i := 0 to Count - 1 do
    begin
      X := R.Left + i * (W + Gap);
      AddItem(Kind, i, Rect(X, R.Top, IfThen(i = Count - 1, R.Right, X + W), R.Bottom));
    end;
end;

// The links side by side, each as wide as its text: from X on, or in the middle of Room when that is wider
procedure TStartPage.AddLinks(X, Y, Room: Integer);
var
  i, W, First: Integer;
begin
  First := Length(FItems);
  W := -Px(LinkGap);
  for i := 0 to FLinks.Count - 1 do
    begin
      AddItem(skLink, i, Bounds(X + W + Px(LinkGap), Y, Canvas.TextWidth(FLinks[i]), Px(LinkHeight)));
      W := FItems[High(FItems)].R.Right - X;
    end;
  for i := First to High(FItems) do OffsetRect(FItems[i].R, Max(0, (Room - W) div 2), 0);
end;

procedure TStartPage.Arrange;
begin
  SetLength(FItems, 0);
  FDpi := ThemeUi_DpiOf(Handle);
  SetFont(-13, clWindowText); // the links', measured
  if FLook = slStripe then ArrangeStripe else ArrangeCards;
end;

// The cards side by side, the list from the left one on, the examples under the last card, as many as fit, the links
// under them
procedure TStartPage.ArrangeCards;
var
  i, X, Y, W, Left: Integer;
begin
  with CardLooks[FLook] do
    begin
      W := Max(3 * Px(CardGap), Min(Px(MaxWidth), ClientWidth - 2 * Px(CardsMargin)));
      Left := Max(Px(CardsMargin), (ClientWidth - W) div 2);
      FRight := Left + W;
      AddRow(skAction, Length(FActions), Bounds(Left, Px(CardsTop), W, Px(CardHeight)), Px(CardGap));
      X := FItems[High(FItems)].R.Left;
      FExamplesAt := Point(X, Px(HeadingTop));
      FRows := Max(1, (ClientHeight - Px(ListBottom) - Px(ListTop)) div Px(RowHeight));
      ArrangeList(Rect(Left, Px(ListTop), X - Px(ColumnGap), 0));
      Y := Px(ExamplesTop);
      for i := 0 to EnsureRange((ClientHeight - Y - Px(LinksHeight)) div Px(ExampleStep), 0, FExamples.Count) - 1 do
        begin
          AddItem(skExample, i, Rect(X - Px(ExampleEdge), Y, FRight + Px(ExampleEdge), Y + Px(ExampleHeight)));
          Inc(Y, Px(ExampleStep));
        end;
    end;
  if FExamples.Count > 0 then
    begin
      AddItem(skExamples, 0, Bounds(X, Y, Canvas.TextWidth(FExamplesCaption), Px(LinkHeight)));
      Inc(Y, Px(LinkHeight + 6));
    end;
  AddLinks(X, Y, 0);
end;

// The buttons and the links on the stripe, in the middle of the rest the list and below that the examples side by side,
// as many as are wide enough
procedure TStartPage.ArrangeStripe;
var
  i, Y, W, Left, Top, Room: Integer;
begin
  FLow := ClientHeight < Px(ButtonsTop + Length(FActions) * ButtonStep + LinkHeight + LinksBottom);
  if FLow then Top := Px(LowButtonsTop) else Top := Px(ButtonsTop);
  W := Px(StripeWidth) - 2 * Px(StripeEdge);
  for i := 0 to High(FActions) do
    AddItem(skAction, i, Bounds(Px(StripeEdge), Top + Px(i * ButtonStep), W, Px(ButtonHeight)));
  Y := Max(Top + Px(Length(FActions) * ButtonStep), ClientHeight - Px(LinksBottom + LinkHeight));
  AddLinks(Px(StripeEdge), Y, W);
  Room := ClientWidth - Px(StripeWidth);
  W := EnsureRange(Room - 2 * Px(StripeMargin), Px(StripeMinWidth), Px(StripeMaxWidth));
  Left := Px(StripeWidth) + Max(Px(StripeMargin), (Room - W) div 2);
  FRight := Left + W;
  Room := ClientHeight - Px(StripeListTop);
  FExamplesAt := Point(0, 0);
  if (FExamples.Count > 0) and (Room - Px(ExamplesHeight) >= MinRows * Px(RowHeight)) then
    begin
      FRows := (Room - Px(ExamplesHeight)) div Px(RowHeight);
      FExamplesAt := Point(Left, Px(StripeListTop) + EnsureRange(FRecent.Count, MinRows, FRows) * Px(RowHeight) +
        Px(20 + HeadingGap));
    end
  else
    FRows := Max(1, Room div Px(RowHeight));
  ArrangeList(Rect(Left, Px(StripeListTop), FRight, 0));
  if FExamplesAt.Y = 0 then exit;
  AddRow(skExample, EnsureRange((W + Px(ExampleGap)) div Px(MinExample + ExampleGap), 1, FExamples.Count),
    Bounds(Left, FExamplesAt.Y + Px(ExamplesTop - HeadingGap), W, Px(HighExample)), Px(ExampleGap));
  AddItem(skExamples, 0, Rect(FRight - Canvas.TextWidth(FExamplesCaption), FExamplesAt.Y, FRight,
    FExamplesAt.Y + Px(LinkHeight)));
end;

// The list's FRows rows from FFirst on, their texts between Texts' sides from its top on; the scroll bar beside them
// when not all projects fit
procedure TStartPage.ArrangeList(const Texts: TRect);
var
  i, Y, Bar: Integer;
  Scrolls: boolean;
begin
  FList := Texts;
  FList.Bottom := FList.Top + FRows * Px(RowHeight);
  Scrolls := FRecent.Count > FRows;
  Bar := 0;
  if Scrolls then
    begin
      FFirst := EnsureRange(FFirst, 0, FRecent.Count - FRows);
      // Windows' own, for the system's DPI: RAD Studio's controls have one of this name for their form's
      Bar := MulDiv(Windows.GetSystemMetrics(SM_CXVSCROLL), FDpi, Screen.PixelsPerInch);
      FScroll.PageSize := 0;
      FScroll.SetParams(FFirst, 0, FRecent.Count - 1);
      FScroll.PageSize := FRows;
      FScroll.LargeChange := FRows;
      FScroll.SetBounds(FList.Right + Px(RowEdge) - Bar, FList.Top, Bar, FList.Bottom - FList.Top);
      Inc(Bar, Px(BarGap));
    end
  else
    FFirst := 0;
  FScroll.Visible := Scrolls;
  for i := FFirst to Min(FRecent.Count, FFirst + FRows) - 1 do
    begin
      Y := FList.Top + (i - FFirst) * Px(RowHeight);
      AddItem(skRecent, i, Rect(FList.Left - Px(RowEdge), Y, FList.Right + Px(RowEdge) - Bar, Y + Px(RowHeight - 2)));
    end;
end;

procedure TStartPage.Resize;
begin
  inherited;
  ScrollTo(FFirst);
end;

// The window is on a monitor with another DPI, its size may be the same
procedure TStartPage.WMDpiChangedAfterParent(var Message: TMessage);
begin
  inherited;
  ScrollTo(FFirst);
end;

// The page arranged and painted anew, the Recent list from its project First on (as far as it goes: ArrangeList)
procedure TStartPage.ScrollTo(First: Integer);
begin
  FFirst := First;
  FHot := -1;
  if HandleAllocated then Arrange;
  Invalidate;
end;

procedure TStartPage.ScrollBarScroll(Sender: TObject; ScrollCode: TScrollCode; var ScrollPos: Integer);
begin
  ScrollTo(ScrollPos);
end;

// A row a notch
function TStartPage.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result then exit;
  if FScroll.Visible then ScrollTo(FFirst - WheelDelta div WHEEL_DELTA);
  Result := true;
end;

procedure TStartPage.MouseWheelHandler(var Message: TMessage);
begin
  Message.Result := Perform(CM_MOUSEWHEEL, Message.WParam, Message.LParam);
end;

{ The mouse }

function TStartPage.ItemAt(X, Y: Integer): Integer;
begin
  for Result := 0 to High(FItems) do
    if PtInRect(FItems[Result].R, Point(X, Y)) then exit;
  Result := -1;
end;

procedure TStartPage.SetHot(Value: Integer);
begin
  if Value = FHot then exit;
  FHot := Value;
  if FHot >= 0 then Cursor := crHandPoint else Cursor := crDefault;
  Invalidate;
end;

// The focus, so that the wheel comes here
procedure TStartPage.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if CanFocus then SetFocus;
end;

procedure TStartPage.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  SetHot(ItemAt(X, Y));
end;

procedure TStartPage.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  SetHot(-1);
end;

procedure TStartPage.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  At, i: Integer;
begin
  inherited;
  if Button <> mbLeft then exit;
  At := ItemAt(X, Y);
  if At < 0 then exit;
  i := FItems[At].Index;
  case FItems[At].Kind of
    skAction: FActions[i].Action.Execute;
    skLink: TCustomAction(FLinks.Objects[i]).Execute;
    skRecent: if Assigned(FOnOpen) then FOnOpen(Self, FRecent[i]);
    skExample: if Assigned(FOnOpen) then FOnOpen(Self, FExamples.Names[i]);
    skExamples: if Assigned(FOnExamples) then FOnExamples(Self);
  end;
end;

{ Painting: what every look uses }

procedure TStartPage.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

// Weight: the page's font of this weight ('Semibold', 'Light') where there is one, else bold for the first
procedure TStartPage.SetFont(Height: Integer; Color: TColor; const Weight: string);
begin
  Canvas.Font.Name := FFace;
  Canvas.Font.Style := [];
  if Weight <> '' then
    if Screen.Fonts.IndexOf(FFace + ' ' + Weight) >= 0 then
      Canvas.Font.Name := FFace + ' ' + Weight
    else if Weight = 'Semibold' then
      Canvas.Font.Style := [fsBold];
  Canvas.Font.Height := Px(Height);
  Canvas.Font.Color := Color;
end;

// The headings' and the items' names; Hot: one under the mouse
procedure TStartPage.SetTitleFont(Height: Integer; Hot: boolean);
begin
  SetFont(Height, IfThen(Hot, TealText, clWindowText), 'Semibold');
end;

// Text on one line in R, centred down; Flags: DrawText's kind of ellipsis, its alignment
procedure TStartPage.Line(const Text: string; const R: TRect; Flags: UINT);
var
  Place: TRect;
begin
  Place := R;
  Canvas.Brush.Style := bsClear;
  Windows.DrawText(Canvas.Handle, PChar(Text), Length(Text), Place,
    DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or Flags);
end;

// Text in R in as many lines as it takes there
procedure TStartPage.Words(const Text: string; const R: TRect);
var
  Place: TRect;
begin
  Place := R;
  Canvas.Brush.Style := bsClear;
  Windows.DrawText(Canvas.Handle, PChar(Text), Length(Text), Place, DT_WORDBREAK or DT_NOPREFIX or DT_END_ELLIPSIS);
end;

procedure TStartPage.Fill(const R: TRect; Color: TColor);
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.FillRect(R);
end;

// Path (GDI+'s, deleted here) filled and a line drawn along it, each as opaque as said; 0 leaves it out
procedure TStartPage.Shape(Path: Pointer; Fill, Edge: TColor; FillOpacity, EdgeOpacity, EdgeWidth: Single);
var
  Graphics: GpGraphics;
  Brush: GpBrush;
  Pen: GpPen;
begin
  if GdipCreateFromHDC(Canvas.Handle, Graphics) = 0 then
    begin
      GdipSetSmoothingMode(Graphics, SmoothingModeAntiAlias);
      if FillOpacity > 0 then
        begin
          GdipCreateSolidFill(LfsGPColor(Fill, FillOpacity), Brush);
          GdipFillPath(Graphics, Brush, Path);
          GdipDeleteBrush(Brush);
        end;
      if EdgeOpacity > 0 then
        begin
          GdipCreatePen1(LfsGPColor(Edge, EdgeOpacity), EdgeWidth, UnitWorld, Pen);
          GdipSetPenLineJoin(Pen, LineJoinRound);
          GdipDrawPath(Graphics, Pen, Path);
          GdipDeletePen(Pen);
        end;
      GdipDeleteGraphics(Graphics);
    end;
  GdipDeletePath(Path);
end;

// A box with round corners
procedure TStartPage.Box(const R: TRect; Fill, Edge: TColor; FillOpacity, EdgeOpacity: Single);
begin
  Shape(LfsGPRoundRect(R.Left, R.Top, R.Right - R.Left - 1, R.Bottom - R.Top - 1, Px(Corner)), Fill, Edge, FillOpacity,
    EdgeOpacity, 1);
end;

// The dark part, at the page's top left: a shade across it from there on, the look's lights over it. Calculated for
// 96 dpi and stretched, which a shade does not show: four times the pixels at 192 dpi would hold up a sizing
procedure TStartPage.PaintGround(Width, Height: Integer);
const
  Shades: array[0..2] of TColor = ($006F5446, $00412E25, $001E1510);
  Middle = 0.46; // where the second is
var
  X, Y, i: Integer;
  T, Size: Single;
  Shade: TColor;
  Pixel: PRGBQuad;
  Place: TRect;
begin
  Place := Rect(0, 0, Width, Height);
  Width := Max(1, MulDiv(Width, BaseDpi, FDpi));
  Height := Max(1, MulDiv(Height, BaseDpi, FDpi));
  if (FGround.Width <> Width) or (FGround.Height <> Height) or (FGroundLook <> FLook) then
    with Grounds[FLook] do
      begin
        FGroundLook := FLook;
        FGround.PixelFormat := pf32bit;
        FGround.Width := Width;
        FGround.Height := Height;
        Size := Width * DirX + Height * DirY;
        for Y := 0 to Height - 1 do
          begin
            Pixel := FGround.ScanLine[Y];
            for X := 0 to Width - 1 do
              begin
                T := (X * DirX + Y * DirY) / Size;
                if T < Middle then
                  Shade := LfsBlendColor(Shades[0], Shades[1], T / Middle)
                else
                  Shade := LfsBlendColor(Shades[1], Shades[2], (T - Middle) / (1 - Middle));
                for i := 0 to High(Glows) do
                  with Glows[i] do
                    if Most > 0 then
                      Shade := LfsBlendColor(Shade, Color,
                        Most * Max(0, 1 - Sqrt(Sqr((X / Width - CX) / RX) + Sqr((Y / Height - CY) / RY))));
                Pixel^.rgbRed := GetRValue(Shade);
                Pixel^.rgbGreen := GetGValue(Shade);
                Pixel^.rgbBlue := GetBValue(Shade);
                Inc(Pixel);
              end;
          end;
      end;
  Canvas.StretchDraw(Place, FGround);
end;

// Source, of 32 bits, its colours multiplied by their opacity, smoothly made as large as R
procedure TStartPage.DrawScaled(Source: TBitmap; const R: TRect);
var
  Graphics: GpGraphics;
  Image: GpImage;
begin
  if GdipCreateFromHDC(Canvas.Handle, Graphics) <> 0 then exit;
  GdipSetInterpolationMode(Graphics, InterpolationModeHighQualityBicubic);
  GdipSetPixelOffsetMode(Graphics, PixelOffsetModeHighQuality);
  // The rows of a TBitmap go from the bottom up
  if GdipCreateBitmapFromScan0(Source.Width, Source.Height, -4 * Source.Width, PixelFormat32bppPARGB,
    Source.ScanLine[0], Image) = 0 then
    begin
      GdipDrawImageRectI(Graphics, Image, R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top);
      GdipDisposeImage(Image);
    end;
  GdipDeleteGraphics(Graphics);
end;

// An action's image, Px(ImageSize) wide and high: the list's own when that has the size (a VCL that follows the
// monitors has it made larger), else a scaled one
procedure TStartPage.DrawImage(X, Y, Index: Integer);
const
  ILD_PRESERVEALPHA = $1000;
var
  Image: TBitmap;
begin
  if FImages = nil then exit;
  if FImages.Width = Px(ImageSize) then
    begin
      FImages.Draw(Canvas, X, Y, Index);
      exit;
    end;
  Image := TBitmap.Create;
  try
    Image.PixelFormat := pf32bit;
    Image.Width := FImages.Width;
    Image.Height := FImages.Height;
    FillChar(Image.ScanLine[Image.Height - 1]^, 4 * Image.Width * Image.Height, 0);
    ImageList_Draw(FImages.Handle, Index, Image.Canvas.Handle, 0, 0, ILD_TRANSPARENT or ILD_PRESERVEALPHA);
    DrawScaled(Image, Bounds(X, Y, Px(ImageSize), Px(ImageSize)));
  finally
    Image.Free;
  end;
end;

// In the middle of Room when that is wider
procedure TStartPage.PaintLogo(X, Y, Room: Integer);
var
  W: Integer;
begin
  W := Px(FLogos[FLook].Width) div LogoScale;
  DrawScaled(FLogos[FLook], Bounds(X + Max(0, (Room - W) div 2), Y, W, Px(FLogos[FLook].Height) div LogoScale));
end;

// Name, Note at the right, Text under them, shortened by Ellipsis (DrawText's)
procedure TStartPage.PaintRow(const Place: TRect; const Name, Text, Note: string; Hot: boolean; Ellipsis: UINT);
var
  R: TRect;
begin
  R := Place;
  if Hot then Box(R, Teal, Teal, 0.1, 0);
  InflateRect(R, -Px(RowEdge), 0);
  SetFont(-12, clGrayText);
  Line(Note, R, DT_RIGHT);
  if Note <> '' then Dec(R.Right, Canvas.TextWidth(Note) + Px(16));
  Line(Text, Rect(R.Left, R.Top + Px(22), R.Right, R.Top + Px(41)), Ellipsis);
  SetTitleFont(-15, Hot);
  Line(Name, Rect(R.Left, R.Top + Px(2), R.Right, R.Top + Px(24)));
end;

// The project's name, when its file was changed, its folder
procedure TStartPage.PaintRecent(const Item: TStartItem; Hot: boolean);
var
  Time: TDateTime;
  Changed: string;
begin
  Time := FTimes[Item.Index];
  if Time = 0 then Changed := ''
  else if Trunc(Time) = Date then Changed := 'Today, ' + FormatDateTime('hh:nn', Time)
  else if Trunc(Time) = Date - 1 then Changed := 'Yesterday'
  else Changed := DateToStr(Time);
  PaintRow(Item.R, LfsFileTitle(FRecent[Item.Index]), ExtractFileDir(FRecent[Item.Index]), Changed, Hot,
    DT_PATH_ELLIPSIS);
end;

// In a box, in the light look a row as the recent projects'
procedure TStartPage.PaintExample(const Item: TStartItem; Hot: boolean);
const
  TextHeight = 40; // of both lines
var
  R: TRect;
  Name, Text: string;
begin
  R := Item.R;
  Name := FExamples.Names[Item.Index];
  Text := FExamples.Values[Name];
  Name := LfsFileTitle(Name);
  if FLook = slLight then
    begin
      PaintRow(R, Name, Text, '', Hot, DT_END_ELLIPSIS);
      exit;
    end;
  if Hot then
    Box(R, Teal, Teal, 0.05, 0.9)
  else
    Box(R, clWindow, LfsBlendColor(clWindow, clBtnShadow, 0.35), 1, 1);
  InflateRect(R, -Px(12), -(R.Bottom - R.Top - Px(TextHeight)) div 2);
  SetTitleFont(-14, Hot);
  Line(Name, Rect(R.Left, R.Top - Px(1), R.Right, R.Top + Px(21)));
  SetFont(-12, clGrayText);
  Line(Text, Rect(R.Left, R.Top + Px(19), R.Right, R.Bottom));
end;

// On the stripe its links are light
procedure TStartPage.PaintLink(const Text: string; const Item: TStartItem; Hot: boolean);
const
  Colors: array[boolean, boolean] of TColor = ((TealText, clHotLight), (OnDarkMuted, clWhite)); // on dark, hot
begin
  SetFont(-13, Colors[(FLook = slStripe) and (Item.Kind = skLink), Hot]);
  Line(Text, Item.R, DT_CENTER);
end;

// Drawn here, not by the VCL (csNeedsBorderPaint): RAD Studio's takes another border, hardly seen on white. Windows'
// own is for a light ground
procedure TStartPage.PaintBorder;
var
  Saved: Integer;
begin
  Saved := SaveDC(Canvas.Handle);
  ExcludeClipRect(Canvas.Handle, 1, 1, ClientWidth - 1, ClientHeight - 1);
  if LfsIsDark(Color) then Fill(ClientRect, LfsFaintLine)
  else with {$IFDEF UNICODE} StyleServices {$ELSE} ThemeServices {$ENDIF} do
    DrawElement(Canvas.Handle, GetElementDetails(teEditTextNormal), ClientRect);
  RestoreDC(Canvas.Handle, Saved);
end;

{ Painting: the looks with cards }

// A piece of a race track at the band's right, just lighter than the band: arcs, which a path joins by straights
procedure TStartPage.PaintTrack;
const
  TrackWidth = 16;
  Opacity = 0.055;
  Reach = 520; // from its left end to the page's edge
var
  Path: GpPath;
  Scale: Single;

  // Around X, Y (from the track's left end), clockwise from Start, in degrees
  procedure Arc(X, Y, Radius, Start, Sweep: Single);
  begin
    GdipAddPathArc(Path, ClientWidth - (Reach - X + Radius) * Scale, (Y - Radius) * Scale, 2 * Radius * Scale,
      2 * Radius * Scale, Start, Sweep);
  end;

begin
  Scale := FDpi / BaseDpi;
  GdipCreatePath(FillModeAlternate, Path);
  Arc(Reach + TrackWidth, 121, 1, 90, 1);
  Arc(250, 96, 26, 90, 180);
  Arc(330, 48, 22, 90, -180);
  Arc(150, 60, 34, 270, -135);
  Arc(230, BandHeight + 42, 1, 0, 1);
  Shape(Path, clWhite, clWhite, 0, Opacity, TrackWidth * Scale);
end;

// The logo's row of shift lights from Left to Right, four of each colour
procedure TStartPage.PaintLights(Left, Top, Right: Integer);
const
  Colors: array[0..2] of TColor = (Green, Amber, Red);
var
  i, Width: Integer;
begin
  Fill(Rect(Left, Top, Right, Top + Px(LightsHeight)), clWindow);
  Width := Right - Left + Px(LightsGap);
  for i := 0 to Lights - 1 do
    Fill(Rect(Left + MulDiv(i, Width, Lights), Top, Left + MulDiv(i + 1, Width, Lights) - Px(LightsGap),
      Top + Px(LightsHeight)), Colors[i * Length(Colors) div Lights]);
end;

procedure TStartPage.PaintCards;
var
  Saved: Integer;
begin
  if FLook = slBand then
    begin
      PaintGround(ClientWidth, Px(BandHeight));
      Saved := SaveDC(Canvas.Handle);
      IntersectClipRect(Canvas.Handle, 0, 0, ClientWidth, Px(BandHeight));
      PaintTrack;
      RestoreDC(Canvas.Handle, Saved);
      PaintLights(0, Px(BandHeight) - Px(LightsHeight), ClientWidth);
    end
  else
    PaintLights(FList.Left, Px(LightsTop), FRight);
  with CardLooks[FLook] do
    begin
      PaintLogo(FList.Left, Px(LogoTop));
      SetFont(-15, SubtitleColor);
      Line(FSubtitle, Rect(FList.Left + Px(SubtitleIndent), Px(SubtitleTop), FRight, Px(SubtitleTop + 24)));
      SetTitleFont(-15, false);
      Line('Recent', Rect(FList.Left, Px(HeadingTop), FList.Right, Px(HeadingTop + 26)));
    end;
end;

// The first one, the main one, has its image on LfsUI's colour, and its edge in it
procedure TStartPage.PaintCard(const Item: TStartItem; Hot: boolean);
const
  Tile = 34;
var
  R, Place: TRect;
  Usable, Main: boolean;
begin
  R := Item.R;
  with FActions[Item.Index] do
    begin
      Usable := Action.Enabled;
      Main := Usable and (Item.Index = 0);
      Box(R, clWindow, clWindow, 1, 1);
      if Hot and Usable then
        Box(R, Teal, Teal, 0.06, 1)
      else if Main then
        Box(R, clWindow, Teal, 1, 0.8)
      else
        Box(R, clWindow, LfsBlendColor(clWindow, clBtnShadow, 0.5), 1, 1);
      InflateRect(R, -Px(14), 0);
      if R.Right - R.Left >= Px(FullCard - 28) then
        begin
          Place := Bounds(R.Left, R.Top + Px((CardHeight - Tile) div 2), Px(Tile), Px(Tile));
          if Main then Box(Place, Teal, Teal, 1, 1) else Box(Place, clBtnFace, clBtnFace, 1, 1);
          DrawImage(Place.Left + Px(Tile - ImageSize) div 2, Place.Top + Px(Tile - ImageSize) div 2,
            IfThen(Main, DarkImage, Image));
          if not Usable then Box(Place, clBtnFace, clBtnFace, 0.5, 0);
          SetFont(-12, clGrayText);
          Line(ShortCutToText(Action.ShortCut), Rect(R.Left, R.Top + Px(10), R.Right, R.Top + Px(32)), DT_RIGHT);
          Inc(R.Left, Px(Tile + 14));
        end;
      if Usable then SetTitleFont(-15, Hot) else SetFont(-15, clGrayText, 'Semibold');
      Line(Caption, Rect(R.Left, R.Top + Px(10), R.Right, R.Top + Px(32)));
      SetFont(-13, clGrayText);
      Words(Text, Rect(R.Left, R.Top + Px(33), R.Right, R.Bottom - Px(7)));
    end;
end;

{ Painting: the stripe }

procedure TStartPage.PaintStripe;
begin
  PaintGround(Px(StripeWidth), ClientHeight);
  PaintLogo(0, Px(StripeLogoTop), Px(StripeWidth));
  if not FLow then
    begin
      SetFont(-25, clWhite, 'Light');
      Line(FTitle, Rect(0, Px(TitleTop), Px(StripeWidth), Px(StripeSubtitleTop)), DT_CENTER);
      SetFont(-13, OnDarkMuted);
      Line(FSubtitle, Rect(0, Px(StripeSubtitleTop), Px(StripeWidth), Px(StripeSubtitleTop + 24)), DT_CENTER);
    end;
  SetFont(-20, clWindowText);
  Line('Recent projects', Rect(FList.Left, Px(StripeHeadingTop), FRight, Px(StripeHeadingTop + 30)));
  if FExamplesAt.Y = 0 then exit;
  Fill(Rect(FList.Left, FExamplesAt.Y - Px(HeadingGap), FRight, FExamplesAt.Y - Px(HeadingGap) + 1), clBtnFace);
end;

// The first one, the main one, is filled
procedure TStartPage.PaintButton(const Item: TStartItem; Hot: boolean);
var
  R: TRect;
begin
  R := Item.R;
  with FActions[Item.Index] do
    begin
      if not Action.Enabled then
        Box(R, clWhite, clWhite, 0.03, 0.08)
      else if Item.Index > 0 then
        Box(R, clWhite, clWhite, IfThen(Hot, 0.16, 0.07), IfThen(Hot, 0.35, 0.17))
      else if Hot then
        Box(R, TealLight, TealLight, 1, 1)
      else
        Box(R, LfsBlendColor(Teal, TealLight, 0.4), TealLight, 1, 0.6);
      DrawImage(R.Left + Px(14), (R.Top + R.Bottom - Px(ImageSize)) div 2, DarkImage);
      if not Action.Enabled then SetFont(-15, OnDarkFaint)
      else if Item.Index = 0 then SetFont(-15, clWhite, 'Semibold')
      else SetFont(-15, OnDark);
      Line(Caption, Rect(R.Left + Px(43), R.Top, R.Right - Px(12), R.Bottom - Px(2)));
      SetFont(-12, OnDarkFaint);
      Line(ShortCutToText(Action.ShortCut), Rect(R.Left + Px(43), R.Top, R.Right - Px(12), R.Bottom - Px(1)), DT_RIGHT);
    end;
end;

{ Painting: the page }

procedure TStartPage.Paint;
var
  i: Integer;
  Hot: boolean;
begin
  Fill(ClientRect, Color);
  if FLook = slStripe then PaintStripe else PaintCards;
  if FExamplesAt.Y > 0 then
    begin
      SetTitleFont(-15, false);
      Line('Learn from an example', Rect(FExamplesAt.X, FExamplesAt.Y, FRight, FExamplesAt.Y + Px(26)));
    end;
  if FRecent.Count = 0 then
    begin
      SetFont(-14, clGrayText);
      Words('None yet. Describe your idea to the AI assistant, or open one of the examples.',
        Rect(FList.Left, FList.Top + Px(4), FList.Right, FList.Top + Px(48)));
    end;
  for i := 0 to High(FItems) do
    begin
      Hot := i = FHot;
      case FItems[i].Kind of
        skAction: if FLook = slStripe then PaintButton(FItems[i], Hot) else PaintCard(FItems[i], Hot);
        skRecent: PaintRecent(FItems[i], Hot);
        skExample: PaintExample(FItems[i], Hot);
        skLink: PaintLink(FLinks[FItems[i].Index], FItems[i], Hot);
        skExamples: PaintLink(FExamplesCaption, FItems[i], Hot);
      end;
    end;
  PaintBorder;
end;

end.
