{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsSplitPanel;

{$INCLUDE .\LfsDefines.inc}

// TLfsSplitPanel: a panel split into panes, with bars between them for the mouse, in the IDE too. A pane is a
// TLfsSplitPanel itself, so it can be split again. A bar is no control and nothing is drawn for it: it is the room between
// two panes, in the panel's Color. A pane closed by its bar leaves a strip with dots. Nothing flickers: all panes move in one go, and only what comes into view is painted.

interface

uses
  Windows, Messages, Classes, Graphics, Controls, Forms, LfsClock;

type
  // How the bars run: lsVertical has the panes side by side, lsHorizontal one under the other
  TLfsSplit = (lsVertical, lsHorizontal);

  TLfsSplitPanel = class;
  TLfsSplitPanes = array of TLfsSplitPanel;

  TLfsSplitPanel = class(TCustomControl)
  private
    FAutoSnap: boolean;
    FBarWidth: Integer;
    FClosed: boolean;
    FMinSize: Integer;
    FSplit: TLfsSplit;
    FWanted: TPoint; // the size it was given, for when there is room for it again
    FPlacing: boolean; // the panel it is in moves it: that is no size given to it
    FDragged: TLfsSplitPanel; // the pane the bar that is dragged sizes
    FDragSize, FDragFrom: Integer; // its size and the mouse as the drag began
    FDragWanted: Integer; // its PaneSize then, for when it is closed
    FDragNext: TLfsSplitPanel; // the open pane on the other side of the bar, with its size and PaneSize then
    FDragNextSize, FDragNextWanted: Integer;
    FDragMost: Integer; // the largest size of the one that is dragged with the other one open
    FDragSign: Integer; // -1: the pane is after the bar, and grows as the mouse goes back
    FMouse: Integer;
    FFrames: TLfsFrameTimer; // during a drag
    FHot: TLfsSplitPanel; // the closed pane whose strip is under the mouse; only compared, it may be gone
    function Along(X, Y: Integer): Integer;
    function Filler(const Shown: TLfsSplitPanes): Integer;
    function PaneSign(Pane: TLfsSplitPanel): Integer;
    function PaneSized(X, Y: Integer): TLfsSplitPanel;
    function BarUnderCursor: boolean;
    function IsShut(Pane: TLfsSplitPanel): boolean;
    function StripArea(Pane: TLfsSplitPanel): TRect;
    function StripAt(X, Y: Integer): TLfsSplitPanel;
    function StripSize: Integer;
    function GetPaneSize: Integer;
    function GetSplitter: TLfsSplitPanel;
    procedure DragOn(Sender: TObject);
    procedure DrawStrip(Pane: TLfsSplitPanel);
    procedure EndDrag;
    procedure MakeRoom(Pane: TLfsSplitPanel);
    procedure Place(const Area: TRect; var Moves: HDWP);
    procedure SetHot(const Value: TLfsSplitPanel);
    procedure SetBarWidth(const Value: Integer);
    procedure SetClosed(const Value: boolean);
    procedure SetMinSize(const Value: Integer);
    procedure SetPaneSize(const Value: Integer);
    procedure SetSplit(const Value: TLfsSplit);
    procedure Take(Source: TLfsSplitPanel);
    procedure CMDesignHitTest(var Message: TCMDesignHitTest); message CM_DESIGNHITTEST;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure WMSetCursor(var Message: TWMSetCursor); message WM_SETCURSOR;
  protected
    procedure AlignControls(AControl: TControl; var Rect: TRect); override;
    {$IF CompilerVersion >= 31}
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
    {$ELSE}
    procedure ChangeScale(M, D: Integer); override;
    {$IFEND}
    procedure CreateParams(var Params: TCreateParams); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure Paint; override;
    procedure WndProc(var Message: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
    // Its panes in their order, or those with a place now; nil: it is not split
    function Panes(Shown: boolean = false): TLfsSplitPanes;
    // Halves it: the new pane, after the one with all that was in it. nil: it is split already
    function SplitPane(Direction: TLfsSplit): TLfsSplitPanel;
    // Frees this pane with what is in it. The last one left gives what it has to the panel, which is split no more
    procedure RemovePane;
    // The panel it is a pane of, or nil
    property Splitter: TLfsSplitPanel read GetSplitter;
  published
    // As a pane: a bar dragged so far that less than its MinSize is left closes it, on either side of the bar. A double click
    // on a bar closes the pane it sizes, or opens it again
    property AutoSnap: boolean read FAutoSnap write FAutoSnap default true;
    property BarWidth: Integer read FBarWidth write SetBarWidth default 4;
    property BorderWidth;
    // As a pane: of no size, with a strip in its place that a click opens it by, in the IDE too; its PaneSize stays. The
    // last one open is not closed
    property Closed: boolean read FClosed write SetClosed default false;
    // As a pane: no bar makes it smaller
    property MinSize: Integer read FMinSize write SetMinSize default 30;
    // As a pane: its width or height, whichever the bars change, as it was given, also while there is less room or it is
    // closed; to be kept and set again. In a form file only for a closed one, whose width or height is 0 there
    property PaneSize: Integer read GetPaneSize write SetPaneSize stored FClosed;
    property Split: TLfsSplit read FSplit write SetSplit default lsVertical;
    // As a pane: alClient takes the room the others leave; without such a one, or with it closed, the last open pane does
    property Align;
    property Anchors;
    property Color;
    property Enabled;
    property Font;
    property ParentColor;
    property ParentFont;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property TabOrder;
    property Visible;
    property OnResize;
  end;

implementation

uses
  SysUtils, Math, LfsTypes;

constructor TLfsSplitPanel.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csAcceptsControls] - [csSetCaption];
  FAutoSnap := true;
  FBarWidth := 4;
  FMinSize := 30;
  SetBounds(0, 0, 200, 150);
end;

destructor TLfsSplitPanel.Destroy;
begin
  if (Splitter <> nil) and ((Splitter.FDragged = Self) or (Splitter.FDragNext = Self)) then Splitter.EndDrag;
  FreeAndNil(FFrames);
  inherited;
end;

// Without the redraw of the whole window at each new size; in the IDE its outline needs it
procedure TLfsSplitPanel.CreateParams(var Params: TCreateParams);
begin
  inherited;
  if not (csDesigning in ComponentState) then
    Params.WindowClass.style := Params.WindowClass.style and not (CS_HREDRAW or CS_VREDRAW);
end;

// The strips of the closed panes; in the IDE the outline of a pane
procedure TLfsSplitPanel.Paint;
var
  All: TLfsSplitPanes;
  i: Integer;
begin
  All := Panes(true);
  for i := 0 to High(All) do
    if IsShut(All[i]) then DrawStrip(All[i]);
  if not (csDesigning in ComponentState) or (All <> nil) then exit;
  Canvas.Pen.Style := psDot;
  Canvas.Brush.Style := bsClear;
  Canvas.Rectangle(ClientRect);
end;

// Dots as on a handle, under the mouse on a lighter ground: shades of the panel's own Color, so that they fit any theme
procedure TLfsSplitPanel.DrawStrip(Pane: TLfsSplitPanel);
const
  Dots = 5;
  HotShade = 0.6;
  InkShades: array[boolean] of single = (0.6, 0.85);
var
  Area: TRect;
  Ground, Ink: TColor;
  Dot, Step, i: Integer;
begin
  Area := StripArea(Pane);
  Ground := ColorToRGB(Color);
  if LfsIsDark(Ground) then Ink := clWhite else Ink := clBlack;
  Canvas.Brush.Style := bsSolid;
  if Pane = FHot then
    begin
      Canvas.Brush.Color := LfsBlendColor(Ground, clWhite, HotShade);
      Canvas.Pen.Style := psSolid;
      Canvas.Pen.Color := Canvas.Brush.Color;
      Canvas.RoundRect(Area.Left, Area.Top, Area.Right, Area.Bottom, FBarWidth, FBarWidth);
    end;
  Canvas.Brush.Color := LfsBlendColor(Ground, Ink, InkShades[Pane = FHot]);
  Dot := Max(FBarWidth div 2, 1);
  Step := FBarWidth + 1;
  // The first one, then the others along the strip
  Area := Bounds((Area.Left + Area.Right - Dot) div 2, (Area.Top + Area.Bottom - Dot) div 2, Dot, Dot);
  if FSplit = lsVertical then OffsetRect(Area, 0, -(Dots div 2) * Step) else OffsetRect(Area, -(Dots div 2) * Step, 0);
  for i := 1 to Dots do
    begin
      Canvas.FillRect(Area);
      if FSplit = lsVertical then OffsetRect(Area, 0, Step) else OffsetRect(Area, Step, 0);
    end;
end;
{ Panes }

// Of a place or a size what counts for the bars
function TLfsSplitPanel.Along(X, Y: Integer): Integer;
begin
  if FSplit = lsVertical then Result := X else Result := Y;
end;

// Which of these panes takes the room the others leave: one of the open ones, unless all are to be closed
function TLfsSplitPanel.Filler(const Shown: TLfsSplitPanes): Integer;
var
  i: Integer;
begin
  Result := -1;
  for i := High(Shown) downto 0 do
    if not Shown[i].FClosed and ((Result < 0) or (Shown[i].Align = alClient)) then Result := i;
  if Result < 0 then Result := High(Shown);
end;

// Whether a pane is closed now
function TLfsSplitPanel.IsShut(Pane: TLfsSplitPanel): boolean;
var
  Shown: TLfsSplitPanes;
begin
  Result := Pane.FClosed;
  if not Result then exit;
  Shown := Panes(true);
  Result := Shown[Filler(Shown)] <> Pane;
end;

// 1: a pane before the one that takes the rest, it opens to the right or down; -1: one after it
function TLfsSplitPanel.PaneSign(Pane: TLfsSplitPanel): Integer;
var
  Shown: TLfsSplitPanes;
  i: Integer;
begin
  Result := 1;
  Shown := Panes(true);
  for i := 0 to Filler(Shown) do
    if Shown[i] = Pane then exit;
  Result := -1;
end;

// What a closed pane leaves
function TLfsSplitPanel.StripSize: Integer;
begin
  Result := 2 * FBarWidth;
end;

function TLfsSplitPanel.StripArea(Pane: TLfsSplitPanel): TRect;
begin
  if FSplit = lsVertical then
    Result := Bounds(Pane.Left, 0, StripSize, ClientHeight)
  else
    Result := Bounds(0, Pane.Top, ClientWidth, StripSize);
end;

function TLfsSplitPanel.StripAt(X, Y: Integer): TLfsSplitPanel;
begin
  Result := PaneSized(X, Y);
  if (Result <> nil) and not (IsShut(Result) and PtInRect(StripArea(Result), Point(X, Y))) then Result := nil;
end;

function TLfsSplitPanel.GetPaneSize: Integer;
begin
  if Splitter = nil then Result := 0 else Result := Splitter.Along(FWanted.X, FWanted.Y);
end;

procedure TLfsSplitPanel.SetPaneSize(const Value: Integer);
begin
  if Splitter = nil then exit;
  if Splitter.FSplit = lsVertical then FWanted.X := Value else FWanted.Y := Value;
  Splitter.Realign;
end;

// With the form, for a screen of another DPI: the size it was given too, which the inherited one takes from the size now
{$IF CompilerVersion >= 31}
procedure TLfsSplitPanel.ChangeScale(M, D: Integer; isDpiChange: Boolean);
{$ELSE}
procedure TLfsSplitPanel.ChangeScale(M, D: Integer);
{$IFEND}
var
  Wanted: TPoint;
begin
  Wanted := Point(MulDiv(FWanted.X, M, D), MulDiv(FWanted.Y, M, D));
  FBarWidth := Max(MulDiv(FBarWidth, M, D), 1);
  FMinSize := MulDiv(FMinSize, M, D);
  inherited;
  FWanted := Wanted;
  if Splitter <> nil then Splitter.Realign;
end;

function TLfsSplitPanel.GetSplitter: TLfsSplitPanel;
begin
  if Parent is TLfsSplitPanel then Result := TLfsSplitPanel(Parent) else Result := nil;
end;

function TLfsSplitPanel.Panes(Shown: boolean): TLfsSplitPanes;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to ControlCount - 1 do
    if (Controls[i] is TLfsSplitPanel) and (not Shown or Controls[i].Visible or (csDesigning in ComponentState)) then
      begin
        SetLength(Result, Length(Result) + 1);
        Result[High(Result)] := TLfsSplitPanel(Controls[i]);
      end;
end;

procedure TLfsSplitPanel.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  if not FPlacing then FWanted := Point(AWidth, AHeight);
  inherited;
end;

procedure TLfsSplitPanel.Place(const Area: TRect; var Moves: HDWP);
begin
  if EqualRect(Area, BoundsRect) then exit;
  if HandleAllocated and (Moves <> 0) then
    begin
      Moves := DeferWindowPos(Moves, Handle, 0, Area.Left, Area.Top, Area.Right - Area.Left, Area.Bottom - Area.Top,
        SWP_NOZORDER or SWP_NOACTIVATE);
      exit;
    end;
  FPlacing := true;
  try
    BoundsRect := Area;
  finally
    FPlacing := false;
  end;
end;

// Each pane has the size it was given while the others keep their MinSize, one takes the rest (Filler). With too little room
// the ones beside that give way first, so that the bar of an outer pane pushes the inner ones
procedure TLfsSplitPanel.AlignControls(AControl: TControl; var Rect: TRect);
var
  Shown: TLfsSplitPanes;
  Sizes: array of Integer;
  Moves: HDWP;
  Area: TRect;
  Fill, Start, Room, Later, i, j: Integer;
  Redraw: boolean;

  function Least(i: Integer): Integer;
  begin
    if IsShut(Shown[i]) then Result := StripSize else Result := Shown[i].FMinSize;
  end;

begin
  Shown := Panes(true);
  if Shown = nil then
    begin
      inherited;
      exit;
    end;
  Fill := Filler(Shown);
  SetLength(Sizes, Length(Shown));
  Room := Along(Rect.Right, Rect.Bottom) - High(Shown) * FBarWidth;
  Later := 0;
  for i := 0 to High(Shown) do
    Inc(Later, Least(i));
  for j := 0 to High(Shown) - 1 do
    begin
      // Those before it from the first on, then those after it from the last on
      if j < Fill then i := j else i := High(Shown) - j + Fill;
      Dec(Later, Least(i));
      Sizes[i] := Least(i);
      if not IsShut(Shown[i]) then Sizes[i] := Max(Min(Shown[i].PaneSize, Room - Later), Sizes[i]);
      Dec(Room, Sizes[i]);
    end;
  Sizes[Fill] := Max(Room, Shown[Fill].FMinSize);
  Start := 0;
  Redraw := false;
  Moves := BeginDeferWindowPos(Length(Shown));
  for i := 0 to High(Shown) do
    begin
      if FSplit = lsVertical then
        Area := Bounds(Start, 0, Sizes[i], Rect.Bottom)
      else
        Area := Bounds(0, Start, Rect.Right, Sizes[i]);
      if IsShut(Shown[i]) then
        if FSplit = lsVertical then Area.Right := Area.Left else Area.Bottom := Area.Top;
      // A strip that comes, goes or moves is drawn anew: it is no window that Windows would move
      if (IsShut(Shown[i]) or (Along(Shown[i].Width, Shown[i].Height) = 0)) and not EqualRect(Area, Shown[i].BoundsRect) then
        Redraw := true;
      Shown[i].Place(Area, Moves);
      Inc(Start, Sizes[i] + FBarWidth);
    end;
  if Moves <> 0 then EndDeferWindowPos(Moves);
  if Redraw then Invalidate;
end;

procedure TLfsSplitPanel.SetBarWidth(const Value: Integer);
begin
  FBarWidth := Max(Value, 1);
  Realign;
end;

procedure TLfsSplitPanel.SetClosed(const Value: boolean);
begin
  if Value = FClosed then exit;
  FClosed := Value;
  if Splitter = nil then exit;
  Splitter.Realign;
  if not FClosed and not (csLoading in ComponentState) then Splitter.MakeRoom(Self);
end;

// A pane opened has the size it had: what it lacks the one beside it gives, which may have grown into its room
procedure TLfsSplitPanel.MakeRoom(Pane: TLfsSplitPanel);
var
  Shown: TLfsSplitPanes;
  Lacks, Way, i: Integer;
begin
  Shown := Panes(true);
  if not HandleAllocated or (Shown = nil) or (Shown[Filler(Shown)] = Pane) then exit;
  Lacks := Pane.PaneSize - Along(Pane.Width, Pane.Height);
  if Lacks <= 0 then exit;
  Way := PaneSign(Pane);
  i := 0;
  while (i <= High(Shown)) and (Shown[i] <> Pane) do
    Inc(i);
  repeat
    Dec(i, Way);
  until (i < 0) or (i > High(Shown)) or not IsShut(Shown[i]);
  if (i < 0) or (i > High(Shown)) then exit;
  Shown[i].PaneSize := Max(Along(Shown[i].Width, Shown[i].Height) - Lacks, Shown[i].FMinSize);
end;

procedure TLfsSplitPanel.SetMinSize(const Value: Integer);
begin
  FMinSize := Max(Value, 0);
  if Splitter <> nil then Splitter.Realign;
end;

// The other way round the panes begin with the same size each
procedure TLfsSplitPanel.SetSplit(const Value: TLfsSplit);
var
  All: TLfsSplitPanes;
  i: Integer;
begin
  if Value = FSplit then exit;
  FSplit := Value;
  if csLoading in ComponentState then exit;
  All := Panes;
  for i := 0 to High(All) do
    All[i].FWanted := Point(Width div Length(All), Height div Length(All));
  Realign;
end;

// All controls of Source but itself are its own from now on
procedure TLfsSplitPanel.Take(Source: TLfsSplitPanel);
var
  i: Integer;
begin
  DisableAlign;
  try
    i := 0;
    while i < Source.ControlCount do
      if Source.Controls[i] = Self then Inc(i) else Source.Controls[i].Parent := Self;
  finally
    EnableAlign;
  end;
end;

// Split the way the panel it is in is split already, it gets a neighbour there; else two panes of its own
function TLfsSplitPanel.SplitPane(Direction: TLfsSplit): TLfsSplitPanel;
var
  Host, First: TLfsSplitPanel;
  Half: TPoint;
  i: Integer;

  function NewPane: TLfsSplitPanel;
  begin
    Result := TLfsSplitPanel.Create(Owner);
    Result.FBarWidth := FBarWidth;
    Result.FMinSize := FMinSize;
    Result.SetBounds(0, 0, Width - 2 * BorderWidth, Height - 2 * BorderWidth);
    Result.Parent := Host;
  end;

begin
  Result := nil;
  if Panes <> nil then exit;
  Closed := false;
  Host := Splitter;
  First := Self;
  if (Host = nil) or (Host.FSplit <> Direction) then
    begin
      Host := Self;
      FSplit := Direction;
      First := NewPane;
      First.Take(Self);
    end;
  Host.DisableAlign;
  try
    Half := Point((First.Width - Host.FBarWidth) div 2, (First.Height - Host.FBarWidth) div 2);
    Result := NewPane;
    i := 0;
    while Host.Controls[i] <> First do
      Inc(i);
    Host.SetChildOrder(Result, i + 1);
    First.FWanted := Half;
    Result.FWanted := Half;
  finally
    Host.EnableAlign;
  end;
  Host.Realign;
end;

procedure TLfsSplitPanel.RemovePane;
var
  Host: TLfsSplitPanel;
  Others: TLfsSplitPanes;
begin
  Host := Splitter;
  if Host = nil then exit;
  Parent := nil;
  Others := Host.Panes;
  if Length(Others) = 1 then
    begin
      // It has the panel's size by now, so that the anchors of what is in it stay right
      Others[0].Parent := nil;
      Host.FSplit := Others[0].FSplit;
      Host.FBarWidth := Others[0].FBarWidth;
      Host.Take(Others[0]);
      Others[0].Free;
    end;
  Free;
end;

{ Bars }

// The pane that the bar at this place sizes, on its side away from the one that takes the rest, or whose strip is there; nil:
// there is no bar
function TLfsSplitPanel.PaneSized(X, Y: Integer): TLfsSplitPanel;
var
  Shown: TLfsSplitPanes;
  Past, i: Integer;
begin
  Result := nil;
  Shown := Panes(true);
  for i := 0 to High(Shown) do
    if IsShut(Shown[i]) and PtInRect(StripArea(Shown[i]), Point(X, Y)) then
      begin
        Result := Shown[i];
        exit;
      end;
  for i := 0 to High(Shown) - 1 do
    begin
      Past := Along(X - Shown[i].Left - Shown[i].Width, Y - Shown[i].Top - Shown[i].Height);
      if IsShut(Shown[i]) then Dec(Past, StripSize);
      if (Past >= 0) and (Past < FBarWidth) then
        if i < Filler(Shown) then Result := Shown[i] else Result := Shown[i + 1];
    end;
end;

// In the IDE the left button is for the bars; the right one stays the designer's, for its menu
procedure TLfsSplitPanel.CMDesignHitTest(var Message: TCMDesignHitTest);
begin
  if (FDragged <> nil) or ((Message.Keys and MK_LBUTTON <> 0) and (PaneSized(Message.XPos, Message.YPos) <> nil)) then
    Message.Result := 1
  else
    inherited;
end;

// The form designer keeps the cursor and a double click for itself: on a bar they are not shown to it
procedure TLfsSplitPanel.WndProc(var Message: TMessage);
var
  Bar: boolean;
begin
  Bar := false;
  if csDesigning in ComponentState then
    case Message.Msg of
      WM_SETCURSOR: Bar := BarUnderCursor;
      WM_LBUTTONDBLCLK: Bar := PaneSized(TWMMouse(Message).XPos, TWMMouse(Message).YPos) <> nil;
    end;
  if Bar then Dispatch(Message) else inherited;
end;

function TLfsSplitPanel.BarUnderCursor: boolean;
var
  Mouse: TPoint;
begin
  GetCursorPos(Mouse);
  Mouse := ScreenToClient(Mouse);
  Result := (PaneSized(Mouse.X, Mouse.Y) <> nil) and (StripAt(Mouse.X, Mouse.Y) = nil);
end;

procedure TLfsSplitPanel.WMSetCursor(var Message: TWMSetCursor);
const
  BarCursors: array[TLfsSplit] of TCursor = (crHSplit, crVSplit);
begin
  if (Message.HitTest = HTCLIENT) and (Screen.Cursor = crDefault) and BarUnderCursor then
    begin
      Windows.SetCursor(Screen.Cursors[BarCursors[FSplit]]);
      Message.Result := 1;
    end
  else
    inherited;
end;

procedure TLfsSplitPanel.SetHot(const Value: TLfsSplitPanel);
begin
  if Value = FHot then exit;
  FHot := Value;
  Invalidate;
end;

procedure TLfsSplitPanel.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  SetHot(nil);
end;

procedure TLfsSplitPanel.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
const
  FrameRate = 60;
var
  Pane: TLfsSplitPanel;
  Shown: TLfsSplitPanes;
  Fill, Own, i: Integer;
begin
  inherited;
  if (Button <> mbLeft) or (FDragged <> nil) then exit;
  Pane := PaneSized(X, Y);
  if Pane = nil then exit;
  if (ssDouble in Shift) and Pane.FAutoSnap then
    begin
      MouseCapture := false; // the designer keeps the button's release
      Pane.Closed := not Pane.Closed;
      EndDrag; // tells the designer
      exit;
    end;
  FDragged := Pane;
  FDragWanted := FDragged.PaneSize;
  FMouse := Along(X, Y);
  FDragFrom := FMouse;
  FDragSize := Along(FDragged.Width, FDragged.Height);
  if IsShut(FDragged) then FDragSize := StripSize;
  FDragSign := PaneSign(FDragged);
  Shown := Panes(true);
  Fill := Filler(Shown);
  Own := 0;
  while Shown[Own] <> FDragged do
    Inc(Own);
  i := Own;
  repeat
    Inc(i, FDragSign);
  until not IsShut(Shown[i]);
  FDragNext := Shown[i];
  // The panes that AlignControls gives their size before this one keep it, the others can go down to their MinSize
  FDragMost := Along(ClientWidth, ClientHeight) - High(Shown) * FBarWidth;
  for i := 0 to High(Shown) do
    if i <> Own then
      if IsShut(Shown[i]) then
        Dec(FDragMost, StripSize)
      else if (FDragSign > 0) and (i < Own) or (FDragSign < 0) and ((i > Own) or (i < Fill)) then
        Dec(FDragMost, Along(Shown[i].Width, Shown[i].Height))
      else
        Dec(FDragMost, Shown[i].FMinSize);
  FDragNextSize := Along(FDragNext.Width, FDragNext.Height);
  FDragNextWanted := FDragNext.PaneSize;
  FFrames := TLfsFrameTimer.Create(DragOn);
  FFrames.FrameRate := FrameRate;
end;

procedure TLfsSplitPanel.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if FDragged = nil then
    begin
      SetHot(StripAt(X, Y));
      exit;
    end;
  FMouse := Along(X, Y);
  if not (ssLeft in Shift) then EndDrag;
end;

procedure TLfsSplitPanel.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if (Button <> mbLeft) or (FDragged = nil) then exit;
  FMouse := Along(X, Y);
  // A click on a strip
  if FMouse = FDragFrom then FDragged.Closed := false else DragOn(nil);
  EndDrag;
end;

// Once a refresh of the screen, not at each move of the mouse: Windows paints only when no message waits, and a mouse of
// many reports has the next one ready
procedure TLfsSplitPanel.DragOn(Sender: TObject);
var
  Shown: TLfsSplitPanes;
  Sized: TLfsSplitPanel; // the one of the two that has a size of its own, the other one may take the rest
  Size: Integer;
  Shut, NextShut: boolean;
begin
  if FDragged = nil then exit;
  Size := FDragSize + FDragSign * (FMouse - FDragFrom);
  Shut := FDragged.FAutoSnap and (Size < FDragged.FMinSize);
  NextShut := FDragNext.FAutoSnap and not Shut and (Size > FDragMost);
  if (Shut = FDragged.FClosed) and (NextShut = FDragNext.FClosed) and
    (Shut or (Size = Along(FDragged.Width, FDragged.Height))) then exit;
  FDragged.FClosed := Shut;
  FDragNext.FClosed := NextShut;
  Shown := Panes(true);
  Sized := nil;
  if Shown[Filler(Shown)] <> FDragged then
    begin
      if not Shut then Sized := FDragged;
    end
  else if not NextShut then
    Sized := FDragNext;
  DisableAlign;
  try
    // A closed one has its size again as it is opened
    FDragged.PaneSize := FDragWanted;
    FDragNext.PaneSize := FDragNextWanted;
    if Sized = FDragged then
      FDragged.PaneSize := Size
    else if Sized <> nil then
      FDragNext.PaneSize := FDragNextSize - (Size - FDragSize);
  finally
    EnableAlign;
  end;
  if FDragged = nil then exit; // freed in an OnResize
  // No more than there was room for
  if Sized <> nil then Sized.PaneSize := Along(Sized.Width, Sized.Height);
  LfsPaintWindows;
end;

procedure TLfsSplitPanel.EndDrag;
var
  Form: TCustomForm;
begin
  FDragged := nil;
  FDragNext := nil;
  FreeAndNil(FFrames);
  if not (csDesigning in ComponentState) then exit;
  Form := GetParentForm(Self);
  if (Form <> nil) and (Form.Designer <> nil) then Form.Designer.Modified;
end;

end.
