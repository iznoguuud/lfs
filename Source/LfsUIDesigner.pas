unit LfsUIDesigner;

{$INCLUDE .\LfsDefines.inc}

// A design surface for an LFS button layout (Layout: that of the screen edited of Project). It
// draws the layout as LFS shows it, on a screen of the AspectRatio of the LFS screen scaled to
// the control, the 200 x 200
// units placed on it as LFS places them (LfsUIScreenScale), and edits it with the mouse and the
// keyboard:
// - click selects, Shift+click adds or removes, Ctrl+drag or a drag on the bare screen selects
//   the elements inside the band; a click on an element of a group selects the group, a double
//   click on a group selects the element (or inner group) under the mouse, and clicks then
//   select within the group;
// - a drag moves the selection with its children; dropped inside a panel an element becomes
//   one of its children;
// - the handles of a single selected element or group resize it, the elements inside following
//   by their anchors (TLfsUIElement.Resize);
// - with a Tool other than dtSelect a drag (or a click, at the default size) adds an element,
//   and the tool goes back to dtSelect unless Shift is held;
// - arrows move the selection by one unit, Shift+arrows resize it;
// - moves, resizes and inserts snap to the grid (SnapToGrid, GridSize) and, with snap lines
//   shown, to the edges and centres of the other elements and the screen and to their text
//   baselines (SnapLines); Alt held turns snapping off;
// - Ctrl+wheel zooms round the mouse, Ctrl+Plus / Ctrl+Minus zoom, Ctrl+0 fits the screen in the
//   control again (Zoom); a drag with the middle button, or with Shift held, pans, and so do the
//   wheel (Shift+wheel across) and the scroll bars while zoomed in (Shift+click still adds or
//   removes an element, Ctrl+Shift+drag adds a band); the cursor is four arrows meanwhile, and while
//   Shift is held where a drag would pan;
// - Preview shows the layout as LFS does: no grid, outlines, IDs, selection or handles, nothing
//   edited; a drag pans, zoom stays, Esc ends it.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Math, LfsTypes, LfsUI,
  LfsUILayout, LfsUILetters, LfsUIDraw;

const
  // TLfsUIDesigner's default colours
  LfsUIGridColor = $0073675D;
  LfsUISelectionColor = $00FFAA00;
  LfsUIGroupColor = $00FF40C0;
  LfsUIGuideColor = $00FF8800;

type
  TLfsUIDesignerTool = (dtSelect, dtPanel, dtButton, dtText);

  TLfsUIDoubles = array of Double;

  // A snap line shown while dragging: a vertical line at X = Position or a horizontal one at
  // Y = Position, in units; Baseline: text baselines lined up
  TLfsUISnapGuide = record
    Vertical: boolean;
    Position: Double;
    Baseline: boolean;
  end;

  TLfsUIDesignerDrag = (ddNone, ddPending, ddMove, ddResize, ddBand, ddInsert, ddPanPending, ddPan);

  // P: the screen unit under the mouse; Inside: the mouse is over the screen
  TLfsUIPointerEvent = procedure(Sender: TObject; const P: TPoint; Inside: boolean) of object;

  TLfsUIDesigner = class(TLfsUILayoutControl)
  private
    FTool: TLfsUIDesignerTool;
    FShowIDs: boolean;
    FPreview: boolean;
    FColors: array[0..6] of TColor; // the colour properties, by their index
    FAspectRatio: TLfsUIAspectRatio;
    FPlace: TLfsUIScreenPlace;
    FZoom: Double; // 1: the screen fits the control
    FPan: TPoint; // pixels the screen is moved from the middle
    FPanFrom: TPoint; // FPan and the mouse when a pan began
    FPanStart: TPoint;
    FRoom: TPoint; // pixels the screen can pan each way
    FUpdatingView: boolean;
    FBuffer: TBitmap; // the scene with the selection over it, copied to the window
    FScene: TBitmap; // the screen, the layouts under it and the layout, without the selection
    FSceneValid: boolean; // FScene shows the layout as it is (Invalidate: no longer)
    FBackgrounds: TList; // layouts drawn under the layout (SetBackgrounds)
    FDrag: TLfsUIDesignerDrag;
    FGrip: Integer; // resize handle being dragged
    FDown: TPoint; // pixel where the drag began
    FDownUnits: TPoint; // grid point where a band or an insert began
    FCurrent: TPoint; // grid point the band or insert reaches
    FMoved: TPoint; // units moved so far
    FResizeRect: TRect; // bounds when the resize began
    FResizeBounds: TLfsUIElementBoundsArray; // and those of the elements inside
    FMoving: TList;
    FGridSize: Integer;
    FSnapToGrid: boolean;
    FSnapLines: boolean;
    FSnapDistance: Integer;
    FSnapOff: boolean; // Alt held: no snapping
    FTargetsX: TLfsUIDoubles; // edges and centres the drag can snap to
    FTargetsY: TLfsUIDoubles;
    FTargetBaselines: TLfsUIDoubles;
    FMoveRect: TRect; // the elements moved, when the move began
    FMoveBaselines: TLfsUIDoubles; // their text baselines, from the top of FMoveRect
    FGuides: array of TLfsUISnapGuide;
    FPressed: TLfsUIElement; // element clicked: alone selected unless the click becomes a drag
    FHoverID: Integer; // ClickID of the element under the mouse, -1 for none
    FOnEdit: TNotifyEvent;
    FOnPointer: TLfsUIPointerEvent;
    procedure SetTool(const Value: TLfsUIDesignerTool);
    procedure SetShowIDs(const Value: boolean);
    procedure SetPreview(const Value: boolean);
    function GetColor(Index: Integer): TColor;
    procedure SetColor(Index: Integer; const Value: TColor);
    function OutlineColor(Element: TLfsUIElement): TColor;
    procedure SetGridSize(const Value: Integer);
    procedure CollectTargets(Exclude: TList);
    procedure Snap(const Sources, BaseSources: array of Double; Vertical: boolean;
      var Offset: Integer);
    procedure SnapPoint(var P: TPoint);
    procedure DrawGuides(Canvas: TCanvas);
    procedure UnitLine(Canvas: TCanvas; Vertical: boolean; Position: Double);
    procedure SetAspectRatio(const Value: TLfsUIAspectRatio);
    function UnitX(X: Integer): Integer;
    function UnitY(Y: Integer): Integer;
    function GridPoint(X, Y: Integer): TPoint;
    function ElementUnder(X, Y: Integer): TLfsUIElement;
    function HandleRect(const R: TRect; Index: Integer): TRect;
    function HandleAt(X, Y: Integer): Integer;
    function SingleSelected: TLfsUIElement;
    procedure DrawScreen(Canvas: TCanvas);
    procedure DrawElement(Canvas: TCanvas; Element: TLfsUIElement; Background: boolean = false);
    procedure DrawLayout(Canvas: TCanvas; Source: TLfsUILayout; Background: boolean);
    procedure DrawBackgrounds(Canvas: TCanvas);
    procedure DrawSelection(Canvas: TCanvas);
    procedure StartMove;
    function PastThreshold(X, Y: Integer): boolean;
    procedure DragUnits(X, Y: Integer; out DX, DY: Integer);
    procedure DragMove(X, Y: Integer);
    procedure DragResize(X, Y: Integer);
    procedure EndBand(Shift: TShiftState);
    procedure EndInsert(Shift: TShiftState);
    procedure KeyEdit(DX, DY: Integer; Resize: boolean);
    procedure UpdateHover(Shift: TShiftState; X, Y: Integer);
    procedure ModifierChanged(Key: Word; Shift: TShiftState);
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
    procedure UpdateView;
    procedure StartPan(X, Y: Integer);
    procedure PanTo(X, Y: Integer);
    procedure WMHScroll(var Message: TWMHScroll); message WM_HSCROLL;
    procedure WMVScroll(var Message: TWMVScroll); message WM_VSCROLL;
    procedure ZoomAt(Value: Double; const P: TPoint);
    procedure SetZoom(const Value: Double);
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure InvalidateOverlay;
  protected
    procedure Paint; override;
    procedure SelectionChanged; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure CreateWnd; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyUp(var Key: Word; Shift: TShiftState); override;
    procedure DoContextPopup(MousePos: TPoint; var Handled: Boolean); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Drawn again, the layout too; InvalidateOverlay draws only the selection again
    procedure Invalidate; override;
    // The pixel rectangle of a rectangle of units
    function ToPixels(const R: TRect): TRect;
    // A mouse drag is changing the layout
    function Dragging: boolean;
    // Zoomed in or out by a step round the middle; back to the screen fitting the control
    procedure ZoomIn;
    procedure ZoomOut;
    procedure ZoomToFit;
    // There is room to zoom in, to zoom out (zoomed in: not fitted)
    function CanZoomIn: boolean;
    function CanZoomOut: boolean;
    // Layouts (TLfsUILayout) drawn faintly under the layout, not edited (the screens shown with
    // it); none for nil or an empty list. Copied; a layout freed leaves the list.
    procedure SetBackgrounds(Layouts: TList);
    // 1: the screen fits the control; up to 8 times that
    property Zoom: Double read FZoom write SetZoom;
  published
    // The project whose edited screen's layout is shown and edited
    property Project;
    // A frame round it: with Ctl3D a tree view's (TLfsUILayoutControl), else a line
    property BorderStyle;
    property Ctl3D;
    property ParentCtl3D;
    property Tool: TLfsUIDesignerTool read FTool write SetTool default dtSelect;
    property ShowIDs: boolean read FShowIDs write SetShowIDs default true;
    // The layout as LFS shows it, nothing to edit it with (see above); not set while a drag
    // changes the layout
    property Preview: boolean read FPreview write SetPreview default false;
    // The colour round the LFS screen
    property SurfaceColor: TColor index 0 read GetColor write SetColor default clAppWorkSpace;
    // The LFS screen; transparent elements are outlined in a lighter shade of it
    property ScreenColor: TColor index 4 read GetColor write SetColor default LfsUIScreenColor;
    // The line round the LFS screen; clNone: none
    property ScreenBorderColor: TColor index 6 read GetColor write SetColor default clBlack;
    // Every fifth grid line; the lines between are fainter, nearer ScreenColor
    property GridColor: TColor index 5 read GetColor write SetColor default LfsUIGridColor;
    // The outline of a selected element and, lighter, of the one under the mouse
    property SelectionColor: TColor index 1 read GetColor write SetColor default LfsUISelectionColor;
    // The same for a group (the rectangle round its elements)
    property GroupColor: TColor index 2 read GetColor write SetColor default LfsUIGroupColor;
    // The snap lines of edges and centres while dragging (those of text baselines are clFuchsia)
    property GuideColor: TColor index 3 read GetColor write SetColor default LfsUIGuideColor;
    // Units between the grid lines; moves, resizes and inserts snap to them (SnapToGrid)
    property GridSize: Integer read FGridSize write SetGridSize default 10;
    property SnapToGrid: boolean read FSnapToGrid write FSnapToGrid default true;
    // Snap lines: edges and centres snap to those of the other elements, the panels and the
    // screen, text baselines to text baselines; the lines are shown while dragging
    property SnapLines: boolean read FSnapLines write FSnapLines default true;
    // Pixels within which a drag snaps (Alt held: none)
    property SnapDistance: Integer read FSnapDistance write FSnapDistance default 6;
    // The shape of the screen LFS runs on: the units are stretched to it as LFS stretches
    // them, the text is not
    property AspectRatio: TLfsUIAspectRatio read FAspectRatio write SetAspectRatio default ar16x9;
    property Align;
    property Anchors;
    property Constraints;
    property Enabled;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property TabOrder;
    property TabStop default true;
    property Visible;
    // An element was double clicked (it is the one selected)
    property OnEdit: TNotifyEvent read FOnEdit write FOnEdit;
    property OnPointer: TLfsUIPointerEvent read FOnPointer write FOnPointer;
    property OnEnter;
    property OnExit;
    property OnKeyDown;
  end;

implementation

const
  Margin = 8; // pixels around the screen
  HandleSize = 7;
  DragThreshold = 3; // pixels the mouse moves before a click becomes a drag
  MinZoom = 1;
  MaxZoom = 8;
  ZoomStep = 1.25; // a wheel notch or a key
  WheelPan = 40; // pixels a wheel notch pans
  WHEEL_STEP = 120; // a wheel notch
  VK_OEM_PLUS = $BB;
  VK_OEM_MINUS = $BD;
  // The defaults of the colour properties, by their index: SurfaceColor, SelectionColor,
  // GroupColor, GuideColor, ScreenColor, GridColor, ScreenBorderColor
  DefaultColors: array[0..6] of TColor = (clAppWorkSpace, LfsUISelectionColor, LfsUIGroupColor,
    LfsUIGuideColor, LfsUIScreenColor, LfsUIGridColor, clBlack);
  // The grid lines between every fifth: this share of the way from ScreenColor to GridColor
  MinorGridShare = 7 / 16;
  // The layouts under the layout (SetBackgrounds): ScreenColor over them at this opacity
  BackgroundDim = 150;
  // The outline and ID of an element with an ID a layout shown with it has (Reserved)
  ClashColor = clRed;
  ToolKinds: array[dtPanel..dtText] of TLfsUIElementKind = (ekPanel, ekButton, ekText);
  PanCursor = crSizeAll; // as the race map's
  // Handles: 0 top left, then clockwise; the edges each one moves
  HandleCursors: array[0..7] of TCursor = (crSizeNWSE, crSizeNS, crSizeNESW, crSizeWE,
    crSizeNWSE, crSizeNS, crSizeNESW, crSizeWE);
  HandleLeft = [0, 6, 7];
  HandleTop = [0, 1, 2];
  HandleRight = [2, 3, 4];
  HandleBottom = [4, 5, 6];

// Where LFS puts the baseline of an element's text, in units (text centred, capitals LfsCapRatio
// of the height)
function TextBaseline(Element: TLfsUIElement): Double;
begin
  Result := Element.Top + Element.Height * (0.5 + LfsCapRatio(Element.Height) / 2);
end;

procedure AddValue(var Values: TLfsUIDoubles; Value: Double);
begin
  SetLength(Values, Length(Values) + 1);
  Values[High(Values)] := Value;
end;

function NormalRect(const A, B: TPoint): TRect;
begin
  Result := Rect(Min(A.X, B.X), Min(A.Y, B.Y), Max(A.X, B.X), Max(A.Y, B.Y));
end;

{ TLfsUIDesigner }

// Element is one of List or inside one of them
function InOrUnder(Element: TLfsUIElement; List: TList): boolean;
var
  i: Integer;
begin
  for i := 0 to List.Count - 1 do
    if (List[i] = Element) or TLfsUIElement(List[i]).IsAncestorOf(Element) then
      begin
        Result := true;
        exit;
      end;
  Result := false;
end;
constructor TLfsUIDesigner.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque, csCaptureMouse, csClickEvents, csDoubleClicks];
  TabStop := true;
  FBuffer := TBitmap.Create;
  FScene := TBitmap.Create;
  FBackgrounds := TList.Create;
  // Drawn again when the letters change (a capture)
  LfsLetters.AddView(Self);
  FMoving := TList.Create;
  FHoverID := -1;
  FGridSize := 10;
  FSnapToGrid := true;
  FSnapLines := true;
  FSnapDistance := 6;
  FAspectRatio := ar16x9;
  FPlace.ScaleX := 2;
  FPlace.ScaleY := 2;
  FShowIDs := true;
  FZoom := 1;
  Move(DefaultColors, FColors, SizeOf(FColors));
  Width := 320;
  Height := 200;
end;

destructor TLfsUIDesigner.Destroy;
begin
  FMoving.Free;
  FBuffer.Free;
  FScene.Free;
  FBackgrounds.Free;
  inherited;
end;


procedure TLfsUIDesigner.SetTool(const Value: TLfsUIDesignerTool);
begin
  FTool := Value;
  if (FTool = dtSelect) or FPreview then Cursor := crDefault else Cursor := crCross;
end;

procedure TLfsUIDesigner.SetPreview(const Value: boolean);
begin
  if (Value = FPreview) or Dragging then exit;
  FPreview := Value;
  FDrag := ddNone;
  FGuides := nil;
  FHoverID := -1;
  // The tool's cursor, the arrow in a preview
  SetTool(FTool);
  Invalidate;
end;

function TLfsUIDesigner.GetColor(Index: Integer): TColor;
begin
  Result := FColors[Index];
end;

procedure TLfsUIDesigner.SetColor(Index: Integer; const Value: TColor);
begin
  if Value = FColors[Index] then exit;
  FColors[Index] := Value;
  Invalidate;
end;

function TLfsUIDesigner.OutlineColor(Element: TLfsUIElement): TColor;
begin
  if Element.Kind = ekGroup then Result := GroupColor else Result := SelectionColor;
end;

procedure TLfsUIDesigner.SetShowIDs(const Value: boolean);
begin
  FShowIDs := Value;
  Invalidate;
end;

procedure TLfsUIDesigner.SetGridSize(const Value: Integer);
begin
  FGridSize := Max(1, Value);
  Invalidate;
end;

procedure TLfsUIDesigner.SetAspectRatio(const Value: TLfsUIAspectRatio);
begin
  if Value = FAspectRatio then exit;
  FAspectRatio := Value;
  UpdateView;
end;

function TLfsUIDesigner.Dragging: boolean;
begin
  Result := FDrag in [ddMove, ddResize];
end;

// A control loaded from a form file gets its size while loading, when the VCL skips Resize: the
// view is placed once the window exists
procedure TLfsUIDesigner.CreateWnd;
begin
  inherited;
  UpdateView;
end;

procedure TLfsUIDesigner.Resize;
begin
  inherited;
  UpdateView;
end;

// The largest screen of the aspect that fits, times Zoom, in the middle moved by the pan; the pan
// goes as far as the screen's edges (and a margin), and the scroll bars show it when it can
procedure TLfsUIDesigner.UpdateView;
var
  Width, Height: Double;
  Size: TPoint;
  i: Integer;
begin
  if FUpdatingView then exit;
  FUpdatingView := true;
  try
    // Scroll bars coming or going change the client: placed again for its new size
    for i := 1 to 3 do
      begin
        Size := Point(ClientWidth, ClientHeight);
        Height := LfsFitScreenHeight(Size, Margin, FAspectRatio) * FZoom;
        Width := Height * LfsUIAspectRatios[FAspectRatio];
        FRoom := Point(Max(0, Round(Width - ClientWidth) div 2 + Margin),
          Max(0, Round(Height - ClientHeight) div 2 + Margin));
        if FZoom = 1 then FRoom := Point(0, 0);
        FPan := Point(EnsureRange(FPan.X, -FRoom.X, FRoom.X), EnsureRange(FPan.Y, -FRoom.Y, FRoom.Y));
        FPlace := LfsPlaceScreen(Size, Height, FAspectRatio, FPan);
        // Panned furthest right the bar is at its start
        LfsSetScrollBar(Self, SB_HORZ, 2 * FRoom.X + ClientWidth - 1, ClientWidth, FRoom.X - FPan.X);
        LfsSetScrollBar(Self, SB_VERT, 2 * FRoom.Y + ClientHeight - 1, ClientHeight, FRoom.Y - FPan.Y);
        if (Size.X = ClientWidth) and (Size.Y = ClientHeight) then break;
      end;
  finally
    FUpdatingView := false;
  end;
  Invalidate;
end;

procedure TLfsUIDesigner.WMHScroll(var Message: TWMHScroll);
begin
  FPan.X := FRoom.X - LfsScrollPosition(Self, SB_HORZ, Message.ScrollCode, FRoom.X - FPan.X, WheelPan, ClientWidth);
  UpdateView;
end;

procedure TLfsUIDesigner.WMVScroll(var Message: TWMVScroll);
begin
  FPan.Y := FRoom.Y - LfsScrollPosition(Self, SB_VERT, Message.ScrollCode, FRoom.Y - FPan.Y, WheelPan, ClientHeight);
  UpdateView;
end;

// The keys with which a drag pans
function PanKeys(Shift: TShiftState): boolean;
begin
  Result := (ssShift in Shift) and not (ssCtrl in Shift);
end;

// A pan from the mouse at X, Y. Its cursor is set at once too: Cursor shows only when the mouse is
// not captured
procedure TLfsUIDesigner.StartPan(X, Y: Integer);
begin
  FDrag := ddPan;
  FPanStart := Point(X, Y);
  FPanFrom := FPan;
  Cursor := PanCursor;
  Windows.SetCursor(Screen.Cursors[PanCursor]);
end;

procedure TLfsUIDesigner.PanTo(X, Y: Integer);
begin
  FPan := Point(FPanFrom.X + X - FPanStart.X, FPanFrom.Y + Y - FPanStart.Y);
  UpdateView;
end;

// Zoomed to Value with the point of the screen under P (a pixel) staying there
procedure TLfsUIDesigner.ZoomAt(Value: Double; const P: TPoint);
var
  UX, UY: Double;
begin
  Value := EnsureRange(Value, MinZoom, MaxZoom);
  if Value = FZoom then exit;
  UX := (P.X - FPlace.Origin.X) / FPlace.ScaleX;
  UY := (P.Y - FPlace.Origin.Y) / FPlace.ScaleY;
  FZoom := Value;
  UpdateView;
  Inc(FPan.X, Round(P.X - FPlace.Origin.X - UX * FPlace.ScaleX));
  Inc(FPan.Y, Round(P.Y - FPlace.Origin.Y - UY * FPlace.ScaleY));
  UpdateView;
end;

procedure TLfsUIDesigner.SetZoom(const Value: Double);
begin
  ZoomAt(Value, Point(ClientWidth div 2, ClientHeight div 2));
end;

procedure TLfsUIDesigner.ZoomIn;
begin
  Zoom := FZoom * ZoomStep;
end;

procedure TLfsUIDesigner.ZoomOut;
begin
  Zoom := FZoom / ZoomStep;
end;

function TLfsUIDesigner.CanZoomIn: boolean;
begin
  Result := FZoom < MaxZoom;
end;

function TLfsUIDesigner.CanZoomOut: boolean;
begin
  Result := FZoom > MinZoom;
end;

procedure TLfsUIDesigner.ZoomToFit;
begin
  FZoom := 1;
  UpdateView;
end;

// Ctrl: zoomed round the mouse; zoomed in: panned, across with Shift
function TLfsUIDesigner.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result then exit;
  if ssCtrl in Shift then
    ZoomAt(FZoom * Power(ZoomStep, WheelDelta / WHEEL_STEP), ScreenToClient(MousePos))
  else
    begin
      if ssShift in Shift then
        Inc(FPan.X, WheelDelta * WheelPan div WHEEL_STEP)
      else
        Inc(FPan.Y, WheelDelta * WheelPan div WHEEL_STEP);
      UpdateView;
    end;
  Result := true;
end;

// A line across the units: at X = Position (Vertical) or Y = Position, in units
procedure TLfsUIDesigner.UnitLine(Canvas: TCanvas; Vertical: boolean; Position: Double);
var
  R: TRect;
  P: Integer;
begin
  R := ToPixels(Rect(0, 0, LfsUIScreenUnits, LfsUIScreenUnits));
  if Vertical then
    begin
      P := FPlace.Origin.X + Round(Position * FPlace.ScaleX);
      Canvas.MoveTo(P, R.Top);
      Canvas.LineTo(P, R.Bottom);
    end
  else
    begin
      P := FPlace.Origin.Y + Round(Position * FPlace.ScaleY);
      Canvas.MoveTo(R.Left, P);
      Canvas.LineTo(R.Right, P);
    end;
end;

// The size is rounded on its own, not as the difference of the rounded edges: an element keeps
// its pixel size (and its text the same height) wherever it is moved
function TLfsUIDesigner.ToPixels(const R: TRect): TRect;
begin
  Result := LfsUnitsToPixels(FPlace, R);
end;

// The unit cell under a pixel
function TLfsUIDesigner.UnitX(X: Integer): Integer;
begin
  Result := Floor((X - FPlace.Origin.X) / FPlace.ScaleX);
end;

function TLfsUIDesigner.UnitY(Y: Integer): Integer;
begin
  Result := Floor((Y - FPlace.Origin.Y) / FPlace.ScaleY);
end;

// The grid point (corner of unit cells) nearest to a pixel, on the screen
function TLfsUIDesigner.GridPoint(X, Y: Integer): TPoint;
begin
  Result.X := EnsureRange(Round((X - FPlace.Origin.X) / FPlace.ScaleX), 0, LfsUIScreenUnits);
  Result.Y := EnsureRange(Round((Y - FPlace.Origin.Y) / FPlace.ScaleY), 0, LfsUIScreenUnits);
end;

// The element (never a group) drawn on top at a pixel; nil for the bare screen or no layout
function TLfsUIDesigner.ElementUnder(X, Y: Integer): TLfsUIElement;
begin
  if Assigned(Layout) then Result := Layout.ElementAt(Point(UnitX(X), UnitY(Y))) else Result := nil;
end;

// The one element or group selected, which the handles resize
function TLfsUIDesigner.SingleSelected: TLfsUIElement;
begin
  if Assigned(Layout) and (Layout.SelectedCount = 1) then
    Result := Layout.Selected[0]
  else
    Result := nil;
end;

function TLfsUIDesigner.HandleRect(const R: TRect; Index: Integer): TRect;
var
  P: TPoint;
begin
  case Index of
    0, 6, 7: P.X := R.Left;
    1, 5: P.X := (R.Left + R.Right) div 2;
  else
    P.X := R.Right - 1;
  end;
  case Index of
    0, 1, 2: P.Y := R.Top;
    3, 7: P.Y := (R.Top + R.Bottom) div 2;
  else
    P.Y := R.Bottom - 1;
  end;
  Result := Bounds(P.X - HandleSize div 2, P.Y - HandleSize div 2, HandleSize, HandleSize);
end;

function TLfsUIDesigner.HandleAt(X, Y: Integer): Integer;
var
  Element: TLfsUIElement;
  R: TRect;
begin
  Element := SingleSelected;
  // None to drag when nothing can be changed
  if Assigned(Element) and not Project.ReadOnly then
    begin
      R := ToPixels(Element.BoundsRect);
      for Result := 0 to 7 do
        if PtInRect(HandleRect(R, Result), Point(X, Y)) then exit;
    end;
  Result := -1;
end;

{ Painting }

procedure TLfsUIDesigner.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure TLfsUIDesigner.DrawScreen(Canvas: TCanvas);
var
  i: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := SurfaceColor;
  Canvas.FillRect(ClientRect);
  Canvas.Brush.Color := ScreenColor;
  Canvas.FillRect(FPlace.Screen);
  // A line every GridSize units, stronger every fifth; none closer than 4 pixels
  if not FPreview and (FGridSize * FPlace.ScaleY >= 4) then
    for i := 1 to (LfsUIScreenUnits - 1) div FGridSize do
      begin
        if i mod 5 = 0 then
          Canvas.Pen.Color := GridColor
        else
          Canvas.Pen.Color := LfsBlendColor(ScreenColor, GridColor, MinorGridShare);
        UnitLine(Canvas, true, i * FGridSize);
        UnitLine(Canvas, false, i * FGridSize);
      end;
  if ScreenBorderColor <> clNone then
    begin
      Canvas.Brush.Style := bsClear;
      Canvas.Pen.Color := ScreenBorderColor;
      Canvas.Rectangle(FPlace.Screen.Left - 1, FPlace.Screen.Top - 1, FPlace.Screen.Right + 1, FPlace.Screen.Bottom + 1);
    end;
end;

// Background: an element of a layout drawn under the layout, without outline or ID
procedure TLfsUIDesigner.DrawElement(Canvas: TCanvas; Element: TLfsUIElement; Background: boolean = false);
var
  R, T: TRect;
  ID: string;
  Clash: boolean;
begin
  R := ToPixels(Element.BoundsRect);
  if Element.Background = bgTransparent then
    begin
      // Not drawn by LFS: an outline to find it by (none in a preview, as in LFS)
      if not FPreview and not Background then
        begin
          Canvas.Brush.Style := bsClear;
          Canvas.Pen.Color := LfsBlendColor(ScreenColor, clWhite, 0.35);
          Canvas.Pen.Style := psDot;
          Canvas.Rectangle(R);
          Canvas.Pen.Style := psSolid;
        end;
    end;
  LfsDrawButton(Canvas, R, FPlace.ScaleY, Element);
  if FPreview or Background then exit;
  // An ID a layout shown with this one has: in red
  Clash := Element.ClickID in Layout.Reserved;
  if Clash then
    begin
      Canvas.Brush.Style := bsClear;
      Canvas.Pen.Color := ClashColor;
      Canvas.Rectangle(R);
    end;
  if FShowIDs then
    begin
      ID := IntToStr(Element.ClickID);
      T := Rect(R.Left, R.Top, R.Left + 6 * Length(ID) + 4, R.Top + 11);
      if Clash then
        LfsFillAlpha(Canvas, T, ClashColor, 220)
      else
        LfsFillAlpha(Canvas, T, clBlack, 140);
      LfsDrawText(Canvas, ID, T, 7, clYellow, baCenter);
    end;
end;

procedure TLfsUIDesigner.DrawSelection(Canvas: TCanvas);
var
  i, h: Integer;
  R: TRect;
  Single: boolean;
  Hover: TLfsUIElement;
begin
  Canvas.Brush.Style := bsClear;
  if FHoverID >= 0 then
    begin
      Hover := Layout.Selectable(Layout.Find(FHoverID));
      if Assigned(Hover) and not Layout.IsSelected(Hover) then
        begin
          Canvas.Pen.Color := LfsBlendColor(OutlineColor(Hover), clWhite, 0.5);
          Canvas.Rectangle(ToPixels(Hover.BoundsRect));
        end;
    end;
  Single := SingleSelected <> nil;
  for i := 0 to Layout.SelectedCount - 1 do
    begin
      R := ToPixels(Layout.Selected[i].BoundsRect);
      Canvas.Brush.Style := bsClear;
      Canvas.Pen.Color := OutlineColor(Layout.Selected[i]);
      Canvas.Rectangle(R);
      // A group among others: the rectangle round its elements, without handles
      if not Single and (Layout.Selected[i].Kind = ekGroup) then continue;
      for h := 0 to 7 do
        if Single or not Odd(h) then
          begin
            if Single then Canvas.Brush.Color := clWhite else Canvas.Brush.Color := clSilver;
            Canvas.Brush.Style := bsSolid;
            Canvas.Rectangle(HandleRect(R, h));
          end;
    end;
  if FDrag in [ddMove, ddResize, ddInsert] then DrawGuides(Canvas);
  case FDrag of
    ddBand:
      begin
        Canvas.Brush.Style := bsSolid;
        Canvas.DrawFocusRect(ToPixels(NormalRect(FDownUnits, FCurrent)));
      end;
    ddInsert:
      begin
        Canvas.Brush.Style := bsClear;
        Canvas.Pen.Color := clWhite;
        Canvas.Pen.Style := psDash;
        Canvas.Rectangle(ToPixels(NormalRect(FDownUnits, FCurrent)));
        Canvas.Pen.Style := psSolid;
      end;
  end;
end;

procedure TLfsUIDesigner.SetBackgrounds(Layouts: TList);
var
  i: Integer;
begin
  for i := 0 to FBackgrounds.Count - 1 do
    TComponent(FBackgrounds[i]).RemoveFreeNotification(Self);
  FBackgrounds.Clear;
  if Assigned(Layouts) then
    for i := 0 to Layouts.Count - 1 do
      if Layouts[i] <> Layout then
        begin
          FBackgrounds.Add(Layouts[i]);
          TComponent(Layouts[i]).FreeNotification(Self);
        end;
  Invalidate;
end;

procedure TLfsUIDesigner.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and Assigned(FBackgrounds) and (FBackgrounds.Remove(AComponent) >= 0) then
    Invalidate;
end;

// Every element of a layout; Background: one under the layout, dimmed by the screen's colour (in
// a preview as LFS shows it)
procedure TLfsUIDesigner.DrawLayout(Canvas: TCanvas; Source: TLfsUILayout; Background: boolean);
var
  Elements: TList;
  i: Integer;
begin
  Elements := TList.Create;
  try
    Source.GetElements(Elements);
    for i := 0 to Elements.Count - 1 do
      begin
        DrawElement(Canvas, Elements[i], Background);
        if Background and not FPreview then
          LfsFillAlpha(Canvas, ToPixels(TLfsUIElement(Elements[i]).BoundsRect), ScreenColor, BackgroundDim);
      end;
  finally
    Elements.Free;
  end;
end;

// The layouts under the layout
procedure TLfsUIDesigner.DrawBackgrounds(Canvas: TCanvas);
var
  i: Integer;
begin
  for i := 0 to FBackgrounds.Count - 1 do
    DrawLayout(Canvas, FBackgrounds[i], true);
end;

procedure TLfsUIDesigner.Invalidate;
begin
  FSceneValid := false;
  inherited;
end;

// The hover, the selection, a band or an insert changed, not the layout: the scene kept
procedure TLfsUIDesigner.InvalidateOverlay;
begin
  inherited Invalidate;
end;

procedure TLfsUIDesigner.SelectionChanged;
begin
  InvalidateOverlay;
end;

// The scene is drawn when it changed (Invalidate), the selection over a copy of it each time
procedure TLfsUIDesigner.Paint;
begin
  if (FScene.Width <> ClientWidth) or (FScene.Height <> ClientHeight) then
    begin
      FScene.Width := ClientWidth;
      FScene.Height := ClientHeight;
      FBuffer.Width := ClientWidth;
      FBuffer.Height := ClientHeight;
      FSceneValid := false;
    end;
  if not FSceneValid then
    begin
      DrawScreen(FScene.Canvas);
      DrawBackgrounds(FScene.Canvas);
      if Assigned(Layout) then DrawLayout(FScene.Canvas, Layout, false);
      FSceneValid := true;
    end;
  if FPreview or (Layout = nil) then
    Canvas.Draw(0, 0, FScene)
  else
    begin
      BitBlt(FBuffer.Canvas.Handle, 0, 0, ClientWidth, ClientHeight, FScene.Canvas.Handle, 0, 0, SRCCOPY);
      DrawSelection(FBuffer.Canvas);
      Canvas.Draw(0, 0, FBuffer);
    end;
end;

{ Snapping }

// The edges, centres and baselines a drag snaps to: the screen's and those of the elements but
// Exclude and their descendants
procedure TLfsUIDesigner.CollectTargets(Exclude: TList);
var
  Elements: TList;
  i: Integer;
  Element: TLfsUIElement;
  R: TRect;
begin
  FTargetsX := nil;
  FTargetsY := nil;
  FTargetBaselines := nil;
  AddValue(FTargetsX, 0);
  AddValue(FTargetsX, LfsUIScreenUnits / 2);
  AddValue(FTargetsX, LfsUIScreenUnits);
  AddValue(FTargetsY, 0);
  AddValue(FTargetsY, LfsUIScreenUnits / 2);
  AddValue(FTargetsY, LfsUIScreenUnits);
  Elements := TList.Create;
  try
    Layout.GetElements(Elements);
    for i := 0 to Elements.Count - 1 do
      begin
        Element := Elements[i];
        if Assigned(Exclude) and InOrUnder(Element, Exclude) then continue;
        R := Element.BoundsRect;
        AddValue(FTargetsX, R.Left);
        AddValue(FTargetsX, (R.Left + R.Right) / 2);
        AddValue(FTargetsX, R.Right);
        AddValue(FTargetsY, R.Top);
        AddValue(FTargetsY, (R.Top + R.Bottom) / 2);
        AddValue(FTargetsY, R.Bottom);
        if Element.Text <> '' then AddValue(FTargetBaselines, TextBaseline(Element));
      end;
  finally
    Elements.Free;
  end;
end;

// The whole units that bring the closest of Sources onto a target (or a grid line), or of
// BaseSources onto a target baseline, within SnapDistance pixels; Vertical: along X. Adds the
// snap line shown.
procedure TLfsUIDesigner.Snap(const Sources, BaseSources: array of Double; Vertical: boolean;
  var Offset: Integer);
var
  Reach, Best, BestMiss, Scale, Grid: Double;
  i, j, BestOffset: Integer;
  Targets: TLfsUIDoubles;
  Found, Guide, Baseline: boolean;
  GuidePosition: Double;

  // Positions are whole units: of the targets within reach, the one an offset of whole units
  // meets most exactly wins (a centre half a unit away does not beat an edge a unit away),
  // then the nearest
  procedure Consider(Source, Target: Double; IsGuide, IsBaseline: boolean);
  var
    Offset: Integer;
    Miss: Double;
  begin
    if Abs(Target - Source) > Reach then exit;
    Offset := Round(Target - Source);
    Miss := Abs(Target - Source - Offset);
    if Found and ((Miss > BestMiss + 1E-6) or
      ((Abs(Miss - BestMiss) <= 1E-6) and (Abs(Target - Source) >= Abs(Best)))) then exit;
    Best := Target - Source;
    BestMiss := Miss;
    BestOffset := Offset;
    Found := true;
    Guide := IsGuide;
    Baseline := IsBaseline;
    GuidePosition := Target;
  end;

begin
  Offset := 0;
  if FSnapOff then exit;
  if Vertical then Scale := FPlace.ScaleX else Scale := FPlace.ScaleY;
  Reach := FSnapDistance / Scale;
  Best := Reach;
  BestMiss := 1;
  BestOffset := 0;
  Found := false;
  Guide := false;
  Baseline := false;
  GuidePosition := 0;
  if FSnapLines then
    begin
      if Vertical then Targets := FTargetsX else Targets := FTargetsY;
      for i := 0 to High(Sources) do
        for j := 0 to High(Targets) do
          Consider(Sources[i], Targets[j], true, false);
      for i := 0 to High(BaseSources) do
        for j := 0 to High(FTargetBaselines) do
          Consider(BaseSources[i], FTargetBaselines[j], true, true);
    end;
  // A grid line only when no element is as close
  if FSnapToGrid then
    for i := 0 to High(Sources) do
      begin
        Grid := Round(Sources[i] / FGridSize) * FGridSize;
        if not Found or (Abs(Grid - Sources[i]) < Abs(Best) - 1E-6) then Consider(Sources[i], Grid, false, false);
      end;
  if not Found then exit;
  Offset := BestOffset;
  if Guide then
    begin
      SetLength(FGuides, Length(FGuides) + 1);
      FGuides[High(FGuides)].Vertical := Vertical;
      FGuides[High(FGuides)].Position := GuidePosition;
      FGuides[High(FGuides)].Baseline := Baseline;
    end;
end;

procedure TLfsUIDesigner.SnapPoint(var P: TPoint);
var
  DX, DY: Integer;
begin
  FGuides := nil;
  Snap([P.X], [], true, DX);
  Snap([P.Y], [], false, DY);
  P.X := EnsureRange(P.X + DX, 0, LfsUIScreenUnits);
  P.Y := EnsureRange(P.Y + DY, 0, LfsUIScreenUnits);
end;

// Snap lines across the screen: edges blue, baselines magenta
procedure TLfsUIDesigner.DrawGuides(Canvas: TCanvas);
var
  i: Integer;
begin
  Canvas.Pen.Style := psDot;
  Canvas.Brush.Style := bsClear;
  for i := 0 to High(FGuides) do
    begin
      if FGuides[i].Baseline then Canvas.Pen.Color := clFuchsia else Canvas.Pen.Color := GuideColor;
      UnitLine(Canvas, FGuides[i].Vertical, FGuides[i].Position);
    end;
  Canvas.Pen.Style := psSolid;
end;

{ Mouse }

procedure TLfsUIDesigner.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Element: TLfsUIElement;
begin
  inherited;
  if CanFocus then SetFocus;
  // The second press of a double click comes after DblClick, which may have shown a dialog that
  // took the release: no drag from it, and the mouse let go
  if ssDouble in Shift then
    begin
      FDrag := ddNone;
      MouseCapture := false;
      exit;
    end;
  // The middle button pans, and the left one in a preview, which edits nothing
  if (Button = mbMiddle) or (FPreview and (Button = mbLeft)) then
    begin
      StartPan(X, Y);
      exit;
    end;
  if (Layout = nil) or FPreview then exit;
  Element := Layout.Selectable(ElementUnder(X, Y));
  if Button = mbRight then
    begin
      // The popup menu works on the element clicked
      if Assigned(Element) and not Layout.IsSelected(Element) then Layout.Select(Element);
      exit;
    end;
  if Button <> mbLeft then exit;
  FDown := Point(X, Y);
  FDownUnits := GridPoint(X, Y);
  FCurrent := FDownUnits;
  FPressed := nil;
  FSnapOff := ssAlt in Shift;
  FGuides := nil;
  if (FTool <> dtSelect) and not Project.ReadOnly then
    begin
      CollectTargets(nil);
      SnapPoint(FDownUnits);
      FCurrent := FDownUnits;
      FDrag := ddInsert;
    end
  else if HandleAt(X, Y) >= 0 then
    begin
      FGrip := HandleAt(X, Y);
      FResizeRect := SingleSelected.BoundsRect;
      FResizeBounds := SingleSelected.SaveBounds;
      FMoving.Clear;
      FMoving.Add(SingleSelected);
      CollectTargets(FMoving);
      FMoving.Clear;
      Layout.BeginUpdate;
      FDrag := ddResize;
    end
  else if PanKeys(Shift) then
    begin
      // A click adds or removes the element, a drag pans
      FPressed := Element;
      FDrag := ddPanPending;
    end
  else if (ssCtrl in Shift) or (Element = nil) then
    begin
      if not (ssShift in Shift) then Layout.ClearSelection;
      FDrag := ddBand;
    end
  else
    begin
      if Layout.IsSelected(Element) then
        FPressed := Element
      else
        Layout.Select(Element);
      FDrag := ddPending;
    end;
  InvalidateOverlay;
end;

procedure TLfsUIDesigner.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  P: TPoint;
begin
  inherited;
  FSnapOff := ssAlt in Shift;
  case FDrag of
    ddNone: UpdateHover(Shift, X, Y);
    ddPanPending:
      if PastThreshold(X, Y) then
        begin
          StartPan(FDown.X, FDown.Y);
          PanTo(X, Y);
        end;
    ddPan: PanTo(X, Y);
    ddPending:
      if PastThreshold(X, Y) and not Project.ReadOnly then
        begin
          Layout.GetTopSelection(FMoving);
          StartMove;
          FMoved := Point(0, 0);
          Layout.BeginUpdate;
          FDrag := ddMove;
          DragMove(X, Y);
        end;
    ddMove: DragMove(X, Y);
    ddResize: DragResize(X, Y);
    ddBand:
      begin
        FCurrent := GridPoint(X, Y);
        InvalidateOverlay;
      end;
    ddInsert:
      begin
        FCurrent := GridPoint(X, Y);
        SnapPoint(FCurrent);
        InvalidateOverlay;
      end;
  end;
  if Assigned(FOnPointer) then
    begin
      P := Point(UnitX(X), UnitY(Y));
      FOnPointer(Self, P, (P.X >= 0) and (P.Y >= 0) and (P.X < LfsUIScreenUnits) and (P.Y < LfsUIScreenUnits));
    end;
end;

procedure TLfsUIDesigner.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Drag: TLfsUIDesignerDrag;
begin
  inherited;
  if FDrag = ddPan then
    begin
      FDrag := ddNone;
      UpdateHover(Shift, X, Y);
      exit;
    end;
  if Button <> mbLeft then exit;
  Drag := FDrag;
  FDrag := ddNone;
  try
    case Drag of
      ddPending:
        if Assigned(FPressed) then Layout.Select(FPressed);
      ddPanPending:
        if Assigned(FPressed) then Layout.Toggle(FPressed);
      ddMove:
        try
          Layout.Adopt(FMoving);
        finally
          Layout.EndUpdate;
        end;
      ddResize: Layout.EndUpdate;
      ddBand: EndBand(Shift);
      ddInsert: EndInsert(Shift);
    end;
  finally
    FMoving.Clear;
    FResizeBounds := nil;
    FGuides := nil;
    Invalidate;
  end;
end;

// The moved elements' area and text baselines when the move begins, and what they snap to
procedure TLfsUIDesigner.StartMove;
var
  Elements: TList;
  i: Integer;
  Element: TLfsUIElement;
begin
  FMoveRect := TLfsUIElement(FMoving[0]).BoundsRect;
  for i := 1 to FMoving.Count - 1 do
    UnionRect(FMoveRect, FMoveRect, TLfsUIElement(FMoving[i]).BoundsRect);
  FMoveBaselines := nil;
  Elements := TList.Create;
  try
    Layout.GetElements(Elements);
    for i := 0 to Elements.Count - 1 do
      begin
        Element := Elements[i];
        if (Element.Text <> '') and InOrUnder(Element, FMoving) then
          AddValue(FMoveBaselines, TextBaseline(Element) - FMoveRect.Top);
      end;
  finally
    Elements.Free;
  end;
  CollectTargets(FMoving);
end;

// The mouse moved far enough from where it went down for a drag
function TLfsUIDesigner.PastThreshold(X, Y: Integer): boolean;
begin
  Result := Abs(X - FDown.X) + Abs(Y - FDown.Y) > DragThreshold;
end;

// How far the mouse moved from where it went down, in units
procedure TLfsUIDesigner.DragUnits(X, Y: Integer; out DX, DY: Integer);
begin
  DX := Round((X - FDown.X) / FPlace.ScaleX);
  DY := Round((Y - FDown.Y) / FPlace.ScaleY);
end;

procedure TLfsUIDesigner.DragMove(X, Y: Integer);
var
  DX, DY, SnapX, SnapY, i: Integer;
  R: TRect;
  Baselines: TLfsUIDoubles;
begin
  DragUnits(X, Y, DX, DY);
  // Where the elements would be, snapped
  R := FMoveRect;
  OffsetRect(R, DX, DY);
  SetLength(Baselines, Length(FMoveBaselines));
  for i := 0 to High(Baselines) do
    Baselines[i] := R.Top + FMoveBaselines[i];
  FGuides := nil;
  Snap([R.Left, (R.Left + R.Right) / 2, R.Right], [], true, SnapX);
  Snap([R.Top, (R.Top + R.Bottom) / 2, R.Bottom], Baselines, false, SnapY);
  DX := DX + SnapX - FMoved.X;
  DY := DY + SnapY - FMoved.Y;
  Layout.MoveBy(FMoving, DX, DY);
  Inc(FMoved.X, DX);
  Inc(FMoved.Y, DY);
  Invalidate;
end;

procedure TLfsUIDesigner.DragResize(X, Y: Integer);
var
  R: TRect;
  DX, DY, Snapped: Integer;
begin
  DragUnits(X, Y, DX, DY);
  R := FResizeRect;
  FGuides := nil;
  // The moving edges snap
  if FGrip in HandleLeft then
    begin
      Snap([R.Left + DX], [], true, Snapped);
      R.Left := EnsureRange(R.Left + DX + Snapped, 0, R.Right - 1);
    end;
  if FGrip in HandleRight then
    begin
      Snap([R.Right + DX], [], true, Snapped);
      R.Right := EnsureRange(R.Right + DX + Snapped, R.Left + 1, LfsUIScreenUnits);
    end;
  if FGrip in HandleTop then
    begin
      Snap([R.Top + DY], [], false, Snapped);
      R.Top := EnsureRange(R.Top + DY + Snapped, 0, R.Bottom - 1);
    end;
  if FGrip in HandleBottom then
    begin
      Snap([R.Bottom + DY], [], false, Snapped);
      R.Bottom := EnsureRange(R.Bottom + DY + Snapped, R.Top + 1, LfsUIScreenUnits);
    end;
  // From where the resize began: the anchored elements lose nothing to rounding or to a panel
  // made small on the way
  SingleSelected.RestoreBounds(FResizeBounds);
  SingleSelected.Resize(R);
  Invalidate;
end;

// A group is selected when all of it is inside the band
procedure TLfsUIDesigner.EndBand(Shift: TShiftState);
var
  Elements, Inside: TList;
  Band: TRect;
  i: Integer;
  Element: TLfsUIElement;
begin
  Band := NormalRect(FDownUnits, FCurrent);
  Elements := TList.Create;
  Inside := TList.Create;
  try
    if ssShift in Shift then
      for i := 0 to Layout.SelectedCount - 1 do
        Inside.Add(Layout.Selected[i]);
    Layout.GetElements(Elements);
    for i := 0 to Elements.Count - 1 do
      begin
        if not LfsUIContainsRect(Band, TLfsUIElement(Elements[i]).BoundsRect) then continue;
        Element := Layout.Selectable(Elements[i]);
        if LfsUIContainsRect(Band, Element.TreeRect) and (Inside.IndexOf(Element) < 0) then
          Inside.Add(Element);
      end;
    Layout.SelectList(Inside);
  finally
    Inside.Free;
    Elements.Free;
  end;
end;

procedure TLfsUIDesigner.EndInsert(Shift: TShiftState);
var
  Kind: TLfsUIElementKind;
begin
  Kind := ToolKinds[FTool];
  if not (ssShift in Shift) then Tool := dtSelect;
  Layout.BeginUpdate;
  try
    Layout.Select(Layout.Add(Kind, NormalRect(FDownUnits, FCurrent)));
  finally
    Layout.EndUpdate;
  end;
end;

// A group: the element (or inner group) of it under the mouse selected; an element: OnEdit
procedure TLfsUIDesigner.DblClick;
var
  Group, Element: TLfsUIElement;
  P: TPoint;
begin
  inherited;
  if (Layout = nil) or FPreview or (Layout.SelectedCount <> 1) then exit;
  Group := Layout.Selected[0];
  if Group.Kind <> ekGroup then
    begin
      if Assigned(FOnEdit) then FOnEdit(Self);
      exit;
    end;
  P := ScreenToClient(Mouse.CursorPos);
  Element := ElementUnder(P.X, P.Y);
  if (Element = nil) or not Group.IsAncestorOf(Element) then exit;
  while Element.Parent <> Group do
    Element := Element.Parent;
  Layout.Select(Element);
end;

procedure TLfsUIDesigner.UpdateHover(Shift: TShiftState; X, Y: Integer);
var
  Element: TLfsUIElement;
  ID, Handle: Integer;
begin
  // A preview: no hover, the arrow back after a pan
  if FPreview then
    if PanKeys(Shift) then Cursor := PanCursor else Cursor := crDefault;
  if (Layout = nil) or FPreview then exit;
  Handle := HandleAt(X, Y);
  // Over a handle (which sticks out of its element) nothing else is outlined: a press there
  // resizes
  if Handle >= 0 then Element := nil else Element := ElementUnder(X, Y);
  if Assigned(Element) then ID := Element.ClickID else ID := -1;
  Element := Layout.Selectable(Element);
  if ID <> FHoverID then
    begin
      FHoverID := ID;
      InvalidateOverlay;
    end;
  // What a press there does (MouseDown); a project that is read only has no handles
  if (FTool <> dtSelect) and not Project.ReadOnly then
    Cursor := crCross
  else if Handle >= 0 then
    Cursor := HandleCursors[Handle]
  else if PanKeys(Shift) then
    Cursor := PanCursor
  else if Assigned(Element) and Layout.IsSelected(Element) and not Project.ReadOnly then
    Cursor := crSizeAll
  else
    Cursor := crDefault;
end;

procedure TLfsUIDesigner.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHoverID := -1;
  InvalidateOverlay;
  if Assigned(FOnPointer) then FOnPointer(Self, Point(-1, -1), false);
end;

{ Keyboard }

procedure TLfsUIDesigner.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  Message.Result := DLGC_WANTARROWS;
end;

procedure TLfsUIDesigner.KeyEdit(DX, DY: Integer; Resize: boolean);
var
  Elements: TList;
  i: Integer;
  R: TRect;
begin
  if (Layout = nil) or FPreview or Project.ReadOnly or (Layout.SelectedCount = 0) or (FDrag <> ddNone) then exit;
  Elements := TList.Create;
  Layout.BeginUpdate;
  try
    // Those inside a selected panel or group follow it
    Layout.GetTopSelection(Elements);
    if Resize then
      for i := 0 to Elements.Count - 1 do
        begin
          R := TLfsUIElement(Elements[i]).BoundsRect;
          R.Right := EnsureRange(R.Right + DX, R.Left + 1, LfsUIScreenUnits);
          R.Bottom := EnsureRange(R.Bottom + DY, R.Top + 1, LfsUIScreenUnits);
          TLfsUIElement(Elements[i]).Resize(R);
        end
    else
      Layout.MoveElements(Elements, DX, DY);
  finally
    Layout.EndUpdate;
    Elements.Free;
  end;
  Invalidate;
end;

// Shift or Ctrl pressed or released: the cursor for a press where the mouse rests
procedure TLfsUIDesigner.ModifierChanged(Key: Word; Shift: TShiftState);
var
  P: TPoint;
begin
  if not (Key in [VK_SHIFT, VK_CONTROL]) or (FDrag <> ddNone) or not GetCursorPos(P) then exit;
  P := ScreenToClient(P);
  if PtInRect(ClientRect, P) then UpdateHover(Shift, P.X, P.Y);
end;

procedure TLfsUIDesigner.KeyUp(var Key: Word; Shift: TShiftState);
begin
  inherited;
  ModifierChanged(Key, Shift);
end;

procedure TLfsUIDesigner.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  ModifierChanged(Key, Shift);
  case Key of
    VK_LEFT: KeyEdit(-1, 0, ssShift in Shift);
    VK_RIGHT: KeyEdit(1, 0, ssShift in Shift);
    VK_UP: KeyEdit(0, -1, ssShift in Shift);
    VK_DOWN: KeyEdit(0, 1, ssShift in Shift);
    VK_ESCAPE:
      if FPreview then
        Preview := false
      else if FTool <> dtSelect then
        Tool := dtSelect
      else if Assigned(Layout) then
        Layout.ClearSelection;

    VK_ADD, VK_OEM_PLUS:
      if ssCtrl in Shift then ZoomIn else exit;
    VK_SUBTRACT, VK_OEM_MINUS:
      if ssCtrl in Shift then ZoomOut else exit;
    Ord('0'), VK_NUMPAD0:
      if ssCtrl in Shift then ZoomToFit else exit;
  else
    exit;
  end;
  Key := 0;
end;

// No popup menu in a preview: it edits nothing
procedure TLfsUIDesigner.DoContextPopup(MousePos: TPoint; var Handled: Boolean);
begin
  inherited;
  if FPreview then Handled := true;
end;

end.
