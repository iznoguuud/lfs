{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIDesigner;

{$INCLUDE .\LfsDefines.inc}

// A design surface for an LFS button layout (Layout: that of the screen edited of Project). It
// draws the layout as LFS shows it, on a screen of the AspectRatio of the LFS screen scaled to
// the control (arAuto: of the control's own shape), the 200 x 200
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
//   removes an element, Ctrl+Shift+drag adds a band), as TLfsScreenControl has it; the cursor is four
//   arrows meanwhile, and while Shift is held where a drag would pan;
// - Preview shows the layout as LFS does: no grid, outlines, IDs, selection or handles, nothing
//   edited; a drag pans, zoom stays, Esc ends it.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Math, LfsTypes, LfsUI, LfsUILayout, LfsUIDraw;

const
  // TLfsUIDesigner's default colours
  LfsUIGridColor = $0073675D;
  LfsUISelectionColor = $00FFAA00;
  LfsUIGroupColor = $00FF40C0;
  LfsUIGuideColor = $00FF8800;

type
  TLfsUIDesignerTool = (dtSelect, dtPanel, dtButton, dtText);


  // A snap line shown while dragging: a vertical line at X = Position or a horizontal one at
  // Y = Position, in units; Baseline: text baselines lined up
  TLfsUISnapGuide = record
    Vertical: boolean;
    Position: Double;
    Baseline: boolean;
  end;

  TLfsUIDesignerDrag = (ddNone, ddPending, ddMove, ddResize, ddBand, ddInsert, ddPanPending);

  // P: the screen unit under the mouse; Inside: the mouse is over the screen
  TLfsUIPointerEvent = procedure(Sender: TObject; const P: TPoint; Inside: boolean) of object;

  TLfsUIDesigner = class(TLfsScreenControl)
  private
    FTool: TLfsUIDesignerTool;
    FShowIDs: boolean;
    FPreview: boolean;
    FBuffer: TBitmap; // the scene with the selection over it, copied to the window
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
    FTargetsX: TLfsDoubleArray; // edges and centres the drag can snap to
    FTargetsY: TLfsDoubleArray;
    FTargetBaselines: TLfsDoubleArray;
    FMoveRect: TRect; // the elements moved, when the move began
    FMoveBaselines: TLfsDoubleArray; // their text baselines, from the top of FMoveRect
    FGuides: array of TLfsUISnapGuide;
    FPressed: TLfsUIElement; // element clicked: alone selected unless the click becomes a drag
    FHoverID: Integer; // ClickID of the element under the mouse, -1 for none
    FOnEdit: TNotifyEvent;
    FOnPointer: TLfsUIPointerEvent;
    procedure SetTool(const Value: TLfsUIDesignerTool);
    procedure SetShowIDs(const Value: boolean);
    procedure SetPreview(const Value: boolean);
    function OutlineColor(Element: TLfsUIElement): TColor;
    procedure SetGridSize(const Value: Integer);
    procedure CollectTargets(Exclude: TList);
    procedure Snap(const Sources, BaseSources: array of Double; Vertical: boolean;
      var Offset: Integer);
    procedure SnapPoint(var P: TPoint);
    procedure DrawGuides(Canvas: TCanvas);
    procedure UnitLine(Canvas: TCanvas; Vertical: boolean; Position: Double);
    function UnitX(X: Integer): Integer;
    function UnitY(Y: Integer): Integer;
    function GridPoint(X, Y: Integer): TPoint;
    function ElementUnder(X, Y: Integer): TLfsUIElement;
    function HandleRect(const R: TRect; Index: Integer): TRect;
    function HandleAt(X, Y: Integer): Integer;
    function SingleSelected: TLfsUIElement;
    procedure DrawGrid(Canvas: TCanvas);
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
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure DrawContent(Canvas: TCanvas); override;
    procedure PaintScene(Scene: TBitmap); override;
    function PanButton(Button: TMouseButton): boolean; override;
    procedure SelectionChanged; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DblClick; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyUp(var Key: Word; Shift: TShiftState); override;
    procedure DoContextPopup(MousePos: TPoint; var Handled: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // A mouse drag is changing the layout
    function Dragging: boolean;
    // Layouts (TLfsUILayout) drawn faintly under the layout, not edited (the screens shown with
    // it); none for nil or an empty list. Copied; a layout freed leaves the list.
    procedure SetBackgrounds(Layouts: TList);
  published
    // The project whose edited screen's layout is shown and edited
    property Project;
    property Tool: TLfsUIDesignerTool read FTool write SetTool default dtSelect;
    property ShowIDs: boolean read FShowIDs write SetShowIDs default true;
    // The layout as LFS shows it, nothing to edit it with (see above); not set while a drag
    // changes the layout
    property Preview: boolean read FPreview write SetPreview default false;
    // Every fifth grid line, and the units' left and right end; the lines between are fainter, nearer ScreenColor
    property GridColor: TColor index 5 read GetColor write SetColor default LfsUIGridColor;
    // The outline of a selected element and, lighter, of the one under the mouse
    property SelectionColor: TColor index 2 read GetColor write SetColor default LfsUISelectionColor;
    // The same for a group (the rectangle round its elements)
    property GroupColor: TColor index 3 read GetColor write SetColor default LfsUIGroupColor;
    // The snap lines of edges and centres while dragging (those of text baselines are clFuchsia)
    property GuideColor: TColor index 4 read GetColor write SetColor default LfsUIGuideColor;
    // Units between the grid lines; moves, resizes and inserts snap to them (SnapToGrid)
    property GridSize: Integer read FGridSize write SetGridSize default 10;
    property SnapToGrid: boolean read FSnapToGrid write FSnapToGrid default true;
    // Snap lines: edges and centres snap to those of the other elements, the panels and the
    // screen, text baselines to text baselines; the lines are shown while dragging
    property SnapLines: boolean read FSnapLines write FSnapLines default true;
    // Pixels within which a drag snaps (Alt held: none)
    property SnapDistance: Integer read FSnapDistance write FSnapDistance default 6;
    // An element was double clicked (it is the one selected)
    property OnEdit: TNotifyEvent read FOnEdit write FOnEdit;
    property OnPointer: TLfsUIPointerEvent read FOnPointer write FOnPointer;
  end;

implementation

const
  HandleSize = 7;
  DragThreshold = 3; // pixels the mouse moves before a click becomes a drag
  // The grid lines between every fifth: this share of the way from ScreenColor to GridColor
  MinorGridShare = 7 / 16;
  // The layouts under the layout (SetBackgrounds): ScreenColor over them at this opacity
  BackgroundDim = 150;
  // The outline and ID of an element with an ID a layout shown with it has (Reserved)
  ClashColor = clRed;
  ToolKinds: array[dtPanel..dtText] of TLfsUIElementKind = (ekPanel, ekButton, ekText);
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

procedure AddValue(var Values: TLfsDoubleArray; Value: Double);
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
  FBuffer := TBitmap.Create;
  FBackgrounds := TList.Create;
  FMoving := TList.Create;
  FHoverID := -1;
  FGridSize := 10;
  FSnapToGrid := true;
  FSnapLines := true;
  FSnapDistance := 6;
  FShowIDs := true;
  AddColors([LfsUISelectionColor, LfsUIGroupColor, LfsUIGuideColor, LfsUIGridColor]);
end;

destructor TLfsUIDesigner.Destroy;
begin
  FMoving.Free;
  FBuffer.Free;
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

function TLfsUIDesigner.Dragging: boolean;
begin
  Result := FDrag in [ddMove, ddResize];
end;

// The keys with which a drag pans
function PanKeys(Shift: TShiftState): boolean;
begin
  Result := (ssShift in Shift) and not (ssCtrl in Shift);
end;

// A line across the units: at X = Position (Vertical) or Y = Position, in units. One at the screen's far edge is
// inside it, not on its border
procedure TLfsUIDesigner.UnitLine(Canvas: TCanvas; Vertical: boolean; Position: Double);
var
  R: TRect;
  P: Integer;
begin
  R := ToPixels(Rect(0, 0, LfsUIScreenUnits, LfsUIScreenUnits));
  if Vertical then
    begin
      P := Min(Place.Origin.X + Round(Position * Place.ScaleX), Place.Screen.Right - 1);
      Canvas.MoveTo(P, R.Top);
      Canvas.LineTo(P, R.Bottom);
    end
  else
    begin
      P := Min(Place.Origin.Y + Round(Position * Place.ScaleY), Place.Screen.Bottom - 1);
      Canvas.MoveTo(R.Left, P);
      Canvas.LineTo(R.Right, P);
    end;
end;

// The unit cell under a pixel
function TLfsUIDesigner.UnitX(X: Integer): Integer;
begin
  Result := Floor((X - Place.Origin.X) / Place.ScaleX);
end;

function TLfsUIDesigner.UnitY(Y: Integer): Integer;
begin
  Result := Floor((Y - Place.Origin.Y) / Place.ScaleY);
end;

// The grid point (corner of unit cells) nearest to a pixel, on the screen
function TLfsUIDesigner.GridPoint(X, Y: Integer): TPoint;
begin
  Result.X := EnsureRange(Round((X - Place.Origin.X) / Place.ScaleX), 0, LfsUIScreenUnits);
  Result.Y := EnsureRange(Round((Y - Place.Origin.Y) / Place.ScaleY), 0, LfsUIScreenUnits);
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

// A line every GridSize units, stronger every fifth; none closer than 4 pixels. And always one where the units begin
// and one where they end across: a screen wider than 16:9 has room beside them
procedure TLfsUIDesigner.DrawGrid(Canvas: TCanvas);
var
  i: Integer;
begin
  if FPreview then exit;
  if FGridSize * Place.ScaleY >= 4 then
    for i := 1 to (LfsUIScreenUnits - 1) div FGridSize do
      begin
        if i mod 5 = 0 then
          Canvas.Pen.Color := GridColor
        else
          Canvas.Pen.Color := LfsBlendColor(ScreenColor, GridColor, MinorGridShare);
        UnitLine(Canvas, true, i * FGridSize);
        UnitLine(Canvas, false, i * FGridSize);
      end;
  Canvas.Pen.Color := GridColor;
  UnitLine(Canvas, true, 0);
  UnitLine(Canvas, true, LfsUIScreenUnits);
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
  LfsDrawButton(Canvas, R, Place.ScaleY, Element);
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

procedure TLfsUIDesigner.DrawContent(Canvas: TCanvas);
begin
  DrawGrid(Canvas);
  DrawBackgrounds(Canvas);
  if Assigned(Layout) then DrawLayout(Canvas, Layout, false);
end;

// The selection over a copy of the scene
procedure TLfsUIDesigner.PaintScene(Scene: TBitmap);
begin
  if FPreview or (Layout = nil) then
    begin
      inherited;
      exit;
    end;
  FBuffer.Width := Scene.Width;
  FBuffer.Height := Scene.Height;
  BitBlt(FBuffer.Canvas.Handle, 0, 0, Scene.Width, Scene.Height, Scene.Canvas.Handle, 0, 0, SRCCOPY);
  DrawSelection(FBuffer.Canvas);
  Canvas.Draw(0, 0, FBuffer);
end;

procedure TLfsUIDesigner.SelectionChanged;
begin
  InvalidateOverlay;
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
  Targets: TLfsDoubleArray;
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
  if Vertical then Scale := Place.ScaleX else Scale := Place.ScaleY;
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

// The middle button, not in the middle of a drag, and the left one in a preview, which edits nothing
function TLfsUIDesigner.PanButton(Button: TMouseButton): boolean;
begin
  Result := (FDrag = ddNone) and ((Button = mbMiddle) or (FPreview and (Button = mbLeft)));
end;

procedure TLfsUIDesigner.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Element: TLfsUIElement;
begin
  inherited;
  if ssDouble in Shift then FDrag := ddNone;
  if (ssDouble in Shift) or Panning or (Layout = nil) or FPreview then exit;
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
    ddNone: if not Panning then UpdateHover(Shift, X, Y);
    ddPanPending:
      if PastThreshold(X, Y) then
        begin
          FDrag := ddNone;
          StartPan(FDown.X, FDown.Y);
          PanTo(X, Y);
        end;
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
  Panned: boolean;
begin
  Panned := Panning;
  inherited;
  if Panned then
    begin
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
  DX := Round((X - FDown.X) / Place.ScaleX);
  DY := Round((Y - FDown.Y) / Place.ScaleY);
end;

procedure TLfsUIDesigner.DragMove(X, Y: Integer);
var
  DX, DY, SnapX, SnapY, i: Integer;
  R: TRect;
  Baselines: TLfsDoubleArray;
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
    if PanKeys(Shift) then Cursor := LfsUIPanCursor else Cursor := crDefault;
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
    Cursor := LfsUIPanCursor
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
  if (Layout = nil) or FPreview or Project.ReadOnly or (Layout.SelectedCount = 0) or (FDrag <> ddNone) or Panning then exit;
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
  if not (Key in [VK_SHIFT, VK_CONTROL]) or (FDrag <> ddNone) or Panning or not GetCursorPos(P) then exit;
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
