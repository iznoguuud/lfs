unit LfsUIStudio_StartPage;

// The studio's start page, shown while no project is open. At its left a dark stripe, as the setup's: the logo, the
// program's name and what it is for (Title, Subtitle), a button for each action (AddAction, the first one the main one)
// and at the bottom links (AddLink). At its right the recent projects (SetRecent: the name, its folder, when its file
// was changed) and under them some examples (AddExample) with a link to all of them (ExamplesCaption, OnExamples).
// A click on a project or an example raises OnOpen with its file.
// - The Recent list has the room down to the examples: when it holds more projects than fit, it scrolls alone (a scroll
//   bar at its right, the wheel over the page). A window too low for both has no examples. The stripe keeps its width.
// - The stripe's shades are calculated for its size, once for each; the logo is a bitmap with its opacity
//   (LfsUIStudioStart.bmp, a resource made by build.ps1).

interface

uses
  Windows, Messages, Types, SysUtils, Classes, Graphics, Controls, Forms, StdCtrls, ImgList, ActnList, Menus, Math;

type
  TStartPageOpenEvent = procedure(Sender: TObject; const FileName: string) of object;

  // What can be clicked
  TStartItemKind = (skAction, skLink, skRecent, skExample, skExamples);
  TStartItem = record
    Kind: TStartItemKind;
    Index: Integer; // among its kind's
    R: TRect;
  end;

  TStartPage = class(TCustomControl)
  private
    FTitle: string;
    FSubtitle: string;
    FActions, FLinks: TStringList; // the captions, each with its action
    FActionImages: TList; // the image of each action
    FRecent: TStringList; // the recent files
    FTimes: array of TDateTime; // when each was changed, 0 for unknown
    FExamples: TStringList; // file=text
    FExamplesCaption: string;
    FImages: TCustomImageList;
    FScroll: TScrollBar; // the Recent list's, shown while it holds more than fit
    FLogo, FStripe: TBitmap;
    FItems: array of TStartItem; // as they are placed now (Arrange)
    FRight: TRect; // the part beside the stripe: the texts' left and right
    FRows, FFirst: Integer; // the rows of the list that fit, the first one shown
    FExamplesTop: Integer; // 0 without examples
    FLow: boolean; // the stripe has no room for the title and the subtitle
    FHot: Integer; // the item under the mouse, -1 for none
    FFace: string; // the page's font: Segoe UI where there is one
    FOnOpen: TStartPageOpenEvent;
    FOnExamples: TNotifyEvent;
    procedure AddItem(Kind: TStartItemKind; Index: Integer; const R: TRect);
    procedure Arrange;
    procedure ReadTimes;
    procedure ScrollTo(First: Integer);
    procedure ScrollBarScroll(Sender: TObject; ScrollCode: TScrollCode; var ScrollPos: Integer);
    function ItemAt(X, Y: Integer): Integer;
    procedure SetHot(Value: Integer);
    procedure SetFont(Height: Integer; Color: TColor; const Weight: string = '');
    procedure Line(const Text: string; const R: TRect; Flags: UINT = DT_END_ELLIPSIS);
    procedure Box(const R: TRect; Fill, Edge: TColor; FillOpacity, EdgeOpacity: Single);
    procedure MakeStripe;
    procedure PaintStripe;
    procedure PaintAction(const Item: TStartItem; Hot: boolean);
    procedure PaintRecent(const Item: TStartItem; Hot: boolean);
    procedure PaintExample(const Item: TStartItem; Hot: boolean);
    procedure PaintBorder;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure CMShowingChanged(var Message: TMessage); message CM_SHOWINGCHANGED;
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
    // A button of the stripe: Caption beside the image Image of Images (for a dark ground), a click executing Action
    procedure AddAction(Action: TCustomAction; const Caption: string; Image: Integer);
    procedure AddLink(Action: TCustomAction; const Caption: string);
    procedure AddExample(const FileName, Text: string);
    // The recent projects: these files, in their order
    procedure SetRecent(Files: TStrings);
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
  Themes, LfsTypes, LfsGdiP;

const
  // The stripe, from its top
  StripeWidth = 290;
  StripeEdge = 24; // left and right of what is on it
  LogoTop = 30;
  TitleTop = 164;
  SubtitleTop = 200;
  ActionsTop = 252;
  LowActionsTop = 164; // in a low window, without the title and the subtitle
  ActionHeight = 40;
  ActionStep = 50;
  LinkHeight = 24;
  LinksBottom = 26; // from the page's bottom
  // Beside it
  Gap = 44; // from the stripe to the texts
  RightEdge = 36; // the least from the texts to the page's right
  MaxWidth = 860;
  MinWidth = 160;
  HeadingTop = 28;
  ListTop = 70;
  RowHeight = 46;
  RowEdge = 12; // of the box under the mouse, beyond the texts
  MinRows = 3; // the examples stay below so many, and are left out where less fit
  BarGap = 8; // between the list and its scroll bar
  ExamplesHeight = 138; // from the line over them to the page's bottom
  CardsTop = 48; // from that line
  CardHeight = 64;
  CardGap = 12;
  MinCard = 150;
  Corner = 5;

  // LfsUI's colours (the logo's, the setup's stripe)
  Teal = $008D9B0D;
  TealLight = $00B8CD22;
  TealText = $006F7A0A;
  OnDark = $00FAF2EE;
  OnDarkMuted = $00DBC5B9;
  OnDarkFaint = $00C8AD9F;

constructor TStartPage.Create(AOwner: TComponent);
var
  Data: TResourceStream;
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := true;
  Color := clWindow;
  TabStop := true;
  FActions := TStringList.Create;
  FLinks := TStringList.Create;
  FActionImages := TList.Create;
  FExamples := TStringList.Create;
  FRecent := TStringList.Create;
  FStripe := TBitmap.Create;
  FLogo := TBitmap.Create;
  Data := TResourceStream.Create(HInstance, 'LFSUISTUDIOSTART', RT_RCDATA);
  try
    FLogo.LoadFromStream(Data);
  finally
    Data.Free;
  end;
  FHot := -1;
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
begin
  FLogo.Free;
  FStripe.Free;
  FRecent.Free;
  FExamples.Free;
  FActionImages.Free;
  FLinks.Free;
  FActions.Free;
  inherited;
end;

procedure TStartPage.AddAction(Action: TCustomAction; const Caption: string; Image: Integer);
begin
  FActions.AddObject(Caption, Action);
  FActionImages.Add(Pointer(Image));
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
  FHot := -1;
  FFirst := 0;
  Arrange;
  Invalidate;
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

procedure TStartPage.AddItem(Kind: TStartItemKind; Index: Integer; const R: TRect);
begin
  SetLength(FItems, Length(FItems) + 1);
  FItems[High(FItems)].Kind := Kind;
  FItems[High(FItems)].Index := Index;
  FItems[High(FItems)].R := R;
end;

// Everything for the page's size: the list's rows that fit from FFirst, the scroll bar beside them when not all do, the
// examples below them, as many as are wide enough
procedure TStartPage.Arrange;
var
  i, X, Y, W, Top, Bar, Cards, Room: Integer;
  Scrolls: boolean;
begin
  SetLength(FItems, 0);
  // The stripe
  FLow := ClientHeight < ActionsTop + FActions.Count * ActionStep + LinkHeight + LinksBottom;
  if FLow then Top := LowActionsTop else Top := ActionsTop;
  for i := 0 to FActions.Count - 1 do
    AddItem(skAction, i, Bounds(StripeEdge, Top + i * ActionStep, StripeWidth - 2 * StripeEdge, ActionHeight));
  Y := Max(Top + FActions.Count * ActionStep, ClientHeight - LinksBottom - LinkHeight);
  if FLinks.Count > 0 then W := (StripeWidth - 2 * StripeEdge) div FLinks.Count else W := 0;
  for i := 0 to FLinks.Count - 1 do
    AddItem(skLink, i, Bounds(StripeEdge + i * W, Y, W, LinkHeight));
  // The recent projects
  X := StripeWidth + Gap;
  FRight := Rect(X, 0, X + EnsureRange(ClientWidth - RightEdge - RowEdge - X, MinWidth, MaxWidth), ClientHeight);
  FExamplesTop := 0;
  Room := ClientHeight - ListTop;
  if (FExamples.Count > 0) and (Room - ExamplesHeight >= MinRows * RowHeight) then Dec(Room, ExamplesHeight);
  FRows := Max(1, Room div RowHeight);
  if Room < ClientHeight - ListTop then
    FExamplesTop := ListTop + EnsureRange(FRecent.Count, MinRows, FRows) * RowHeight + 20;
  Scrolls := FRecent.Count > FRows;
  Bar := 0;
  if Scrolls then
    begin
      FFirst := EnsureRange(FFirst, 0, FRecent.Count - FRows);
      Bar := GetSystemMetrics(SM_CXVSCROLL);
      FScroll.PageSize := 0;
      FScroll.SetParams(FFirst, 0, FRecent.Count - 1);
      FScroll.PageSize := FRows;
      FScroll.LargeChange := FRows;
      FScroll.SetBounds(FRight.Right + RowEdge - Bar, ListTop, Bar, FRows * RowHeight);
      Inc(Bar, BarGap);
    end
  else
    FFirst := 0;
  FScroll.Visible := Scrolls;
  for i := FFirst to Min(FRecent.Count, FFirst + FRows) - 1 do
    AddItem(skRecent, i, Rect(FRight.Left - RowEdge, ListTop + (i - FFirst) * RowHeight, FRight.Right + RowEdge - Bar,
      ListTop + (i - FFirst + 1) * RowHeight - 2));
  // The examples
  if FExamplesTop = 0 then exit;
  W := FRight.Right - FRight.Left;
  Cards := EnsureRange((W + CardGap) div (MinCard + CardGap), 1, FExamples.Count);
  W := (W - (Cards - 1) * CardGap) div Cards;
  for i := 0 to Cards - 1 do
    AddItem(skExample, i, Bounds(FRight.Left + i * (W + CardGap), FExamplesTop + CardsTop, W, CardHeight));
  // What the division left
  FItems[High(FItems)].R.Right := FRight.Right;
  SetFont(-13, clWindowText);
  W := Canvas.TextWidth(FExamplesCaption);
  AddItem(skExamples, 0, Bounds(FRight.Right - W, FExamplesTop + 14, W, 24));
end;

procedure TStartPage.Resize;
begin
  inherited;
  if HandleAllocated then Arrange;
  Invalidate;
end;

// The Recent list from its project First (as far as it goes)
procedure TStartPage.ScrollTo(First: Integer);
begin
  if not FScroll.Visible then exit;
  FFirst := EnsureRange(First, 0, FRecent.Count - FRows);
  FHot := -1;
  Arrange;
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
  ScrollTo(FFirst - WheelDelta div WHEEL_DELTA);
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
    skAction: TCustomAction(FActions.Objects[i]).Execute;
    skLink: TCustomAction(FLinks.Objects[i]).Execute;
    skRecent: if Assigned(FOnOpen) then FOnOpen(Self, FRecent[i]);
    skExample: if Assigned(FOnOpen) then FOnOpen(Self, FExamples.Names[i]);
    skExamples: if Assigned(FOnExamples) then FOnExamples(Self);
  end;
end;

{ Painting }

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
  Canvas.Font.Height := Height;
  Canvas.Font.Color := Color;
end;

// Text on one line in R, centred down; Flags: DrawText's kind of ellipsis, its alignment
procedure TStartPage.Line(const Text: string; const R: TRect; Flags: UINT);
var
  Place: TRect;
begin
  Place := R;
  Canvas.Brush.Style := bsClear;
  Windows.DrawText(Canvas.Handle, PChar(Text), Length(Text), Place, DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or Flags);
end;

// A box with round corners: Fill and a line round it, each as opaque as said
procedure TStartPage.Box(const R: TRect; Fill, Edge: TColor; FillOpacity, EdgeOpacity: Single);
var
  Graphics: GpGraphics;
  Brush: GpBrush;
  Pen: GpPen;
  Path: GpPath;
begin
  if GdipCreateFromHDC(Canvas.Handle, Graphics) <> 0 then exit;
  GdipSetSmoothingMode(Graphics, SmoothingModeAntiAlias);
  Path := LfsGPRoundRect(R.Left, R.Top, R.Right - R.Left - 1, R.Bottom - R.Top - 1, Corner);
  GdipCreateSolidFill(LfsGPColor(Fill, FillOpacity), Brush);
  GdipFillPath(Graphics, Brush, Path);
  GdipDeleteBrush(Brush);
  GdipCreatePen1(LfsGPColor(Edge, EdgeOpacity), 1, UnitWorld, Pen);
  GdipDrawPath(Graphics, Pen, Path);
  GdipDeletePen(Pen);
  GdipDeletePath(Path);
  GdipDeleteGraphics(Graphics);
end;

// The stripe's ground: a shade across it from the top left down, a light at the top left and one at the bottom
procedure TStartPage.MakeStripe;
const
  Shades: array[0..2] of TColor = ($006F5446, $00412E25, $001E1510);
  Middle = 0.46; // where the second is
  Light = $00CCA693;
  LightBelow = $00C2957F;
  DirX = 0.375; // the shade's direction, one long
  DirY = 0.927;
type
  TPixels = array[0..StripeWidth - 1] of TRGBQuad;
var
  X, Y, H: Integer;
  T, Size: Single;
  Shade: TColor;
  Row: ^TPixels;

  // How much there is of a light at CX, CY of the stripe (parts of it) that ends RX, RY from there
  function Glow(CX, CY, RX, RY, Most: Single): Single;
  begin
    Result := Most * Max(0, 1 - Sqrt(Sqr((X / StripeWidth - CX) / RX) + Sqr((Y / H - CY) / RY)));
  end;

begin
  H := Max(1, ClientHeight);
  if (FStripe.Width = StripeWidth) and (FStripe.Height = H) then exit;
  FStripe.PixelFormat := pf32bit;
  FStripe.Width := StripeWidth;
  FStripe.Height := H;
  Size := StripeWidth * DirX + H * DirY;
  for Y := 0 to H - 1 do
    begin
      Row := FStripe.ScanLine[Y];
      for X := 0 to StripeWidth - 1 do
        begin
          T := (X * DirX + Y * DirY) / Size;
          if T < Middle then
            Shade := LfsBlendColor(Shades[0], Shades[1], T / Middle)
          else
            Shade := LfsBlendColor(Shades[1], Shades[2], (T - Middle) / (1 - Middle));
          Shade := LfsBlendColor(Shade, Light, Glow(0.24, 0, 0.95, 0.42, 0.4));
          Shade := LfsBlendColor(Shade, LightBelow, Glow(0.5, 1.04, 0.9, 0.34, 0.3));
          Row^[X].rgbRed := GetRValue(Shade);
          Row^[X].rgbGreen := GetGValue(Shade);
          Row^[X].rgbBlue := GetBValue(Shade);
        end;
    end;
end;

procedure TStartPage.PaintStripe;
var
  R: TRect;
begin
  MakeStripe;
  Canvas.Draw(0, 0, FStripe);
  LfsAlphaBlend(Canvas.Handle, Bounds((StripeWidth - FLogo.Width) div 2, LogoTop, FLogo.Width, FLogo.Height),
    FLogo.Canvas.Handle, FLogo.Width, FLogo.Height, 255, true);
  if FLow then exit;
  R := Rect(StripeEdge, TitleTop, StripeWidth - StripeEdge, SubtitleTop);
  SetFont(-25, clWhite, 'Light');
  Line(FTitle, R, DT_CENTER);
  SetFont(-13, OnDarkMuted);
  R := Rect(0, SubtitleTop, StripeWidth, SubtitleTop + 24);
  Line(FSubtitle, R, DT_CENTER);
end;

// The first one, the main one, is filled
procedure TStartPage.PaintAction(const Item: TStartItem; Hot: boolean);
var
  R: TRect;
  Action: TCustomAction;
  Key: string;
begin
  R := Item.R;
  Action := TCustomAction(FActions.Objects[Item.Index]);
  if not Action.Enabled then
    Box(R, clWhite, clWhite, 0.03, 0.08)
  else if Item.Index > 0 then
    Box(R, clWhite, clWhite, IfThen(Hot, 0.16, 0.07), IfThen(Hot, 0.35, 0.17))
  else if Hot then
    Box(R, TealLight, TealLight, 1, 1)
  else
    Box(R, LfsBlendColor(Teal, TealLight, 0.4), TealLight, 1, 0.6);
  if Assigned(FImages) then
    FImages.Draw(Canvas, R.Left + 14, (R.Top + R.Bottom - FImages.Height) div 2, Integer(FActionImages[Item.Index]));
  if not Action.Enabled then
    SetFont(-15, OnDarkFaint)
  else if Item.Index = 0 then
    SetFont(-15, clWhite, 'Semibold')
  else
    SetFont(-15, OnDark);
  Line(FActions[Item.Index], Rect(R.Left + 43, R.Top, R.Right - 12, R.Bottom - 2));
  Key := ShortCutToText(Action.ShortCut);
  SetFont(-12, OnDarkFaint);
  Line(Key, Rect(R.Left + 43, R.Top, R.Right - 12, R.Bottom - 1), DT_RIGHT);
end;

// The name, when the file was changed at the right, the folder under them
procedure TStartPage.PaintRecent(const Item: TStartItem; Hot: boolean);
var
  R: TRect;
  Time: TDateTime;
  Changed: string;
begin
  R := Item.R;
  if Hot then Box(R, Teal, Teal, 0.1, 0);
  InflateRect(R, -RowEdge, 0);
  Time := FTimes[Item.Index];
  if Time = 0 then Changed := ''
  else if Trunc(Time) = Date then Changed := 'Today, ' + FormatDateTime('hh:nn', Time)
  else if Trunc(Time) = Date - 1 then Changed := 'Yesterday'
  else Changed := DateToStr(Time);
  SetFont(-12, clGrayText);
  Line(Changed, R, DT_RIGHT);
  if Changed <> '' then Dec(R.Right, Canvas.TextWidth(Changed) + 16);
  Line(ExtractFileDir(FRecent[Item.Index]), Rect(R.Left, R.Top + 22, R.Right, R.Top + 41), DT_PATH_ELLIPSIS);
  if Hot then SetFont(-15, TealText, 'Semibold') else SetFont(-15, clWindowText, 'Semibold');
  Line(LfsFileTitle(FRecent[Item.Index]), Rect(R.Left, R.Top + 2, R.Right, R.Top + 24));
end;

procedure TStartPage.PaintExample(const Item: TStartItem; Hot: boolean);
var
  R: TRect;
begin
  R := Item.R;
  if Hot then
    Box(R, Teal, Teal, 0.05, 0.9)
  else
    Box(R, clWindow, LfsBlendColor(clWindow, clBtnShadow, 0.35), 1, 1);
  InflateRect(R, -12, 0);
  if Hot then SetFont(-14, TealText, 'Semibold') else SetFont(-14, clWindowText, 'Semibold');
  Line(LfsFileTitle(FExamples.Names[Item.Index]), Rect(R.Left, R.Top + 10, R.Right, R.Top + 32));
  SetFont(-12, clGrayText);
  Line(FExamples.Values[FExamples.Names[Item.Index]], Rect(R.Left, R.Top + 31, R.Right, R.Top + 52));
end;

// Drawn here, not by the VCL (csNeedsBorderPaint): RAD Studio's takes another border, hardly seen on white
procedure TStartPage.PaintBorder;
var
  Saved: Integer;
begin
  Saved := SaveDC(Canvas.Handle);
  ExcludeClipRect(Canvas.Handle, 1, 1, ClientWidth - 1, ClientHeight - 1);
  with {$IFDEF UNICODE} StyleServices {$ELSE} ThemeServices {$ENDIF} do
    DrawElement(Canvas.Handle, GetElementDetails(teEditTextNormal), ClientRect);
  RestoreDC(Canvas.Handle, Saved);
end;

procedure TStartPage.Paint;
var
  i: Integer;
  Hot: boolean;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.FillRect(Rect(StripeWidth, 0, ClientWidth, ClientHeight));
  PaintStripe;
  SetFont(-20, clWindowText);
  Line('Recent projects', Rect(FRight.Left, HeadingTop, FRight.Right, HeadingTop + 30));
  if FRecent.Count = 0 then
    begin
      SetFont(-14, clGrayText);
      Line('None yet. Open one of the examples, or describe your idea to the AI assistant.',
        Rect(FRight.Left, ListTop, FRight.Right, ListTop + 24));
    end;
  if FExamplesTop > 0 then
    begin
      Canvas.Brush.Style := bsSolid;
      Canvas.Brush.Color := clBtnFace;
      Canvas.FillRect(Rect(FRight.Left, FExamplesTop, FRight.Right, FExamplesTop + 1));
      SetFont(-15, clWindowText, 'Semibold');
      Line('Learn from an example', Rect(FRight.Left, FExamplesTop + 14, FRight.Right, FExamplesTop + 38));
    end;
  for i := 0 to High(FItems) do
    begin
      Hot := i = FHot;
      case FItems[i].Kind of
        skAction: PaintAction(FItems[i], Hot);
        skRecent: PaintRecent(FItems[i], Hot);
        skExample: PaintExample(FItems[i], Hot);
        skLink:
          begin
            if Hot then SetFont(-13, clWhite) else SetFont(-13, OnDarkMuted);
            Line(FLinks[FItems[i].Index], FItems[i].R, DT_CENTER);
          end;
        skExamples:
          begin
            if Hot then SetFont(-13, clHotLight) else SetFont(-13, TealText);
            Line(FExamplesCaption, FItems[i].R, DT_RIGHT);
          end;
      end;
    end;
  PaintBorder;
end;

end.
