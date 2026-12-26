unit LfsUIStudio_StartPage;

// The studio's start page, shown while no project is open: the program's name as a heading with a line under it
// (Title, Subtitle), a Start column of actions (AddAction: each drawn with its image, a click executes it) and a
// Recent column of the recent projects (SetRecent: the name in bold, its folder in grey under it, the last one
// first; a click raises OnRecentClick with its index). The item under the mouse is drawn in the link colour, the
// cursor a hand. Its edge is a line, the theme's border of an edit box.
// - The Recent list has the room from under its heading to the page's bottom margin: when it holds more projects
//   than fit, it scrolls alone (a scroll bar at its right, the wheel over the page), the heading and the Start
//   column staying. The column narrows with a narrow window (names and folders cut with '...').

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, StdCtrls, ImgList, ActnList, Math;

type
  TStartPageRecentEvent = procedure(Sender: TObject; Index: Integer) of object;

  TStartPage = class(TCustomControl)
  private
    FTitle: string;
    FSubtitle: string;
    FActions: TList; // TCustomAction
    FCaptions: TStringList; // each action's caption here
    FRecent: TStringList; // the recent files
    FImages: TCustomImageList;
    FScroll: TScrollBar; // the Recent list's, shown while it holds more than fit
    // The layout (Arrange): the page's top left, the Recent column's left and width, its list's top, the rows that
    // fit and the first shown
    FOrigin: TPoint;
    FRecentLeft: Integer;
    FRecentWidth: Integer;
    FListTop: Integer;
    FRows: Integer;
    FFirst: Integer;
    FRects: array of TRect; // the items' places: the actions, then the recent files (empty for those not shown)
    FHot: Integer; // the item under the mouse, -1 for none
    FFace: string; // the page's font: Segoe UI where there is one
    FOnRecentClick: TStartPageRecentEvent;
    procedure Arrange;
    procedure ScrollTo(First: Integer);
    procedure ScrollBarScroll(Sender: TObject; ScrollCode: TScrollCode; var ScrollPos: Integer);
    function ItemAt(X, Y: Integer): Integer;
    procedure SetHot(Value: Integer);
    procedure SetFont(Height: Integer; Style: TFontStyles; Color: TColor);
    procedure DrawBorder;
    procedure DrawLine(const Text: string; R: TRect; Ellipsis: UINT = DT_END_ELLIPSIS);
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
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
    // An item of the Start column: Caption beside Action's image, a click executing Action
    procedure AddAction(Action: TCustomAction; const Caption: string);
    // The Recent column: these files, in their order
    procedure SetRecent(Files: TStrings);
    property Images: TCustomImageList read FImages write FImages;
    property Title: string read FTitle write FTitle;
    property Subtitle: string read FSubtitle write FSubtitle;
    property OnRecentClick: TStartPageRecentEvent read FOnRecentClick write FOnRecentClick;
  end;

implementation

uses
  Themes, LfsTypes;

const
  Margin = 32; // the least room round the page
  ColumnGap = 64;
  StartWidth = 220;
  RecentWidth = 400; // the Recent column's width, down to MinRecentWidth in a narrow window
  MinRecentWidth = 160;
  BarGap = 8; // between the Recent list and its scroll bar
  HeadingTop = 0; // the heading, the subtitle and the line under them, from the page's top
  SubtitleTop = 44;
  RuleTop = 76;
  ColumnTop = 100; // the columns' headings
  ItemsTop = 136; // the columns' first items
  ActionHeight = 30;
  RecentHeight = 44;
  MaxPageHeight = 520; // the page's height for its place in the window: a third of what is left above it

constructor TStartPage.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque];
  DoubleBuffered := true;
  Color := clWindow;
  TabStop := true;
  FActions := TList.Create;
  FCaptions := TStringList.Create;
  FRecent := TStringList.Create;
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
  FRecent.Free;
  FCaptions.Free;
  FActions.Free;
  inherited;
end;

procedure TStartPage.AddAction(Action: TCustomAction; const Caption: string);
begin
  FActions.Add(Action);
  FCaptions.Add(Caption);
  Arrange;
  Invalidate;
end;

procedure TStartPage.SetRecent(Files: TStrings);
begin
  FRecent.Assign(Files);
  FHot := -1;
  FFirst := 0;
  Arrange;
  Invalidate;
end;

// The layout for the page's size: the page centred across with a third of the room above it down; the Recent
// column as wide as the window leaves it; its rows that fit, from FFirst, the scroll bar beside them when not all do
procedure TStartPage.Arrange;
var
  i, Row, Bar: Integer;
  Scrolls: boolean;
begin
  FOrigin.X := Max(Margin, (ClientWidth - (StartWidth + ColumnGap + RecentWidth)) div 2);
  FOrigin.Y := Max(Margin, (ClientHeight - MaxPageHeight) div 3);
  FRecentLeft := FOrigin.X + StartWidth + ColumnGap;
  FRecentWidth := Max(MinRecentWidth, Min(RecentWidth, ClientWidth - Margin - FRecentLeft));
  FListTop := FOrigin.Y + ItemsTop;
  FRows := Max(1, (ClientHeight - Margin - FListTop) div RecentHeight);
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
      FScroll.SetBounds(FRecentLeft + FRecentWidth - Bar, FListTop, Bar, FRows * RecentHeight);
      Inc(Bar, BarGap);
    end
  else
    FFirst := 0;
  FScroll.Visible := Scrolls;
  SetLength(FRects, FActions.Count + FRecent.Count);
  for i := 0 to FActions.Count - 1 do
    FRects[i] := Bounds(FOrigin.X, FListTop + i * ActionHeight, StartWidth, ActionHeight);
  for i := 0 to FRecent.Count - 1 do
    begin
      Row := i - FFirst;
      if (Row >= 0) and (Row < FRows) then
        FRects[FActions.Count + i] := Bounds(FRecentLeft, FListTop + Row * RecentHeight, FRecentWidth - Bar, RecentHeight)
      else
        FRects[FActions.Count + i] := Rect(0, 0, 0, 0);
    end;
end;

procedure TStartPage.Resize;
begin
  inherited;
  Arrange;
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

function TStartPage.ItemAt(X, Y: Integer): Integer;
begin
  for Result := 0 to High(FRects) do
    with FRects[Result] do
      if (X >= Left) and (X < Right) and (Y >= Top) and (Y < Bottom) then exit;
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

// An action executed, or OnRecentClick for a recent file
procedure TStartPage.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  i: Integer;
begin
  inherited;
  if Button <> mbLeft then exit;
  i := ItemAt(X, Y);
  if i < 0 then exit;
  if i < FActions.Count then
    TCustomAction(FActions[i]).Execute
  else if Assigned(FOnRecentClick) then
    FOnRecentClick(Self, i - FActions.Count);
end;

procedure TStartPage.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure TStartPage.SetFont(Height: Integer; Style: TFontStyles; Color: TColor);
begin
  Canvas.Font.Name := FFace;
  Canvas.Font.Height := Height;
  Canvas.Font.Style := Style;
  Canvas.Font.Color := Color;
end;

// Text on one line in R, centred down, cut with an ellipsis (Ellipsis: DrawText's kind; DT_PATH_ELLIPSIS for a folder)
procedure TStartPage.DrawLine(const Text: string; R: TRect; Ellipsis: UINT);
begin
  Canvas.Brush.Style := bsClear;
  Windows.DrawText(Canvas.Handle, PChar(Text), Length(Text), R,
    DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or Ellipsis);
end;

// Drawn here, not by the VCL (csNeedsBorderPaint): RAD Studio's takes another border, hardly seen on white
procedure TStartPage.DrawBorder;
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
  i, Right: Integer;
  R: TRect;
  Hot: boolean;
  Action: TCustomAction;
  Muted: TColor;
begin
  Muted := clGrayText;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  DrawBorder;
  Right := FRecentLeft + FRecentWidth;
  // The heading, the subtitle and the line under them
  SetFont(-32, [], clWindowText);
  DrawLine(FTitle, Rect(FOrigin.X, FOrigin.Y + HeadingTop, Right, FOrigin.Y + SubtitleTop));
  SetFont(-15, [], Muted);
  DrawLine(FSubtitle, Rect(FOrigin.X, FOrigin.Y + SubtitleTop, Right, FOrigin.Y + RuleTop - 8));
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := clBtnFace;
  Canvas.FillRect(Rect(FOrigin.X, FOrigin.Y + RuleTop, Right, FOrigin.Y + RuleTop + 1));
  // The columns' headings
  SetFont(-17, [fsBold], clWindowText);
  DrawLine('Start', Rect(FOrigin.X, FOrigin.Y + ColumnTop, FOrigin.X + StartWidth, FListTop - 8));
  DrawLine('Recent', Rect(FRecentLeft, FOrigin.Y + ColumnTop, Right, FListTop - 8));
  // The actions, their image beside them
  for i := 0 to FActions.Count - 1 do
    begin
      Action := FActions[i];
      R := FRects[i];
      Hot := i = FHot;
      if Assigned(FImages) and (Action.ImageIndex >= 0) then
        FImages.Draw(Canvas, R.Left, (R.Top + R.Bottom - FImages.Height) div 2, Action.ImageIndex, Action.Enabled);
      if Hot then SetFont(-15, [], clHotLight) else SetFont(-15, [], clWindowText);
      R.Left := R.Left + 26;
      DrawLine(FCaptions[i], R);
    end;
  // The recent projects shown: the name, the folder under it
  if FRecent.Count = 0 then
    begin
      SetFont(-15, [], Muted);
      DrawLine('No recent projects', Bounds(FRecentLeft, FListTop, FRecentWidth, ActionHeight));
    end;
  for i := 0 to FRecent.Count - 1 do
    begin
      R := FRects[FActions.Count + i];
      if IsRectEmpty(R) then continue;
      Hot := FActions.Count + i = FHot;
      if Hot then SetFont(-15, [fsBold], clHotLight) else SetFont(-15, [fsBold], clWindowText);
      DrawLine(LfsFileTitle(FRecent[i]), Rect(R.Left, R.Top, R.Right, R.Top + 22));
      SetFont(-12, [], Muted);
      DrawLine(ExtractFileDir(FRecent[i]), Rect(R.Left, R.Top + 20, R.Right, R.Top + 38), DT_PATH_ELLIPSIS);
    end;
end;

end.
