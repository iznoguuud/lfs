{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsTimeline;

{$INCLUDE .\LfsDefines.inc}

// What shows a recording of a TLfsGamePlayer beside a race map, each linked by its Player:
// - TLfsTimeline: the recording from left to right, as in a video editor: a ruler with the time of day and the races, under
//   it a row of marks for each kind of moment (Rows), which share the height, and a bar as wide as the whole recording. A
//   click or a drag in the ruler or the rows goes there, a click on a row's name switches its kind (Player.Kinds). A part of
//   the time is shown when it is zoomed (Zoom): the bar's part drawn darker, whose ends zoom and whose middle moves
//   along. Ctrl+wheel zooms round the mouse, the wheel moves along; Plus, Minus and 0 (with Ctrl or without) zoom round
//   the time shown, and to all of it. In hours without anything (Player.Gaps) the rows have a narrow break.
// - TLfsMomentList: the moments, one below the other: the time, a dot in the colour of its kind, the text. The last one
//   up to the time shown is selected; one the user selects goes to its moment.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, StdCtrls, Math, LfsTypes, LfsControls, LfsClock, LfsGamePlayer;

type
  // What the mouse drags: the time, the bar's part in view, one of its ends
  TLfsTimelineDrag = (tdNone, tdTime, tdView, tdStart, tdFinish);

  // A gap of the player's, by At's from the recording's beginning, and its place in the timeline, squeezed
  TLfsTimelineGap = record
    From, Till, Place, Size: Double;
  end;

  TLfsTimeline = class(TLfsPanel, ILfsPlayerView)
  private
    FPlayer: TLfsGamePlayer;
    FRows: TLfsMomentKinds;
    FNameWidth: Integer;
    FGroundColor, FRaceColor: TColor;
    FMarks: TBitmap; // all but the time shown
    FBuffer: TBitmap; // with that, copied to the window in one
    FMade: boolean; // FMarks is as it has to be
    // Places are At's from the recording's beginning, the gaps squeezed
    FGaps: array of TLfsTimelineGap;
    FWhole: Double; // the place of its end
    FFrom, FLong: Double; // the part in view
    FNow: Int64; // the time shown last
    FLineX: Integer; // where its line was painted
    FDrag: TLfsTimelineDrag;
    FDragX: Integer; // where it began, and the part then
    FDragFrom, FDragLong: Double;
    FFrames: TLfsFrameTimer; // while something is dragged
    FMouseX: Integer; // where the mouse is, and whether it was taken there already
    FMoved: boolean;
    procedure SetPlayer(const Value: TLfsGamePlayer);
    procedure SetRows(const Value: TLfsMomentKinds);
    procedure SetNameWidth(const Value: Integer);
    procedure SetGroundColor(const Value: TColor);
    procedure SetRaceColor(const Value: TColor);
    function BarColor(OfRace: boolean; Shade: Single = 0): TColor;
    function RowsHeight: Integer;
    function RowCount(Before: Integer = Ord(High(TLfsMomentKind)) + 1): Integer;
    function RowArea(Kind: TLfsMomentKind): TRect;
    function BarOf(const Row: TRect; Left, Right: Integer): TRect;
    function Span: Integer;
    function IsOpen: boolean;
    function RowsTop: Integer;
    procedure Squeeze;
    function PlaceOf(const At: Int64): Double;
    function AtOf(const Place: Double): Int64;
    procedure SetView(From, Long: Double);
    procedure Follow;
    procedure InvalidateLine(X: Integer);
    procedure ZoomAt(const Value: Double; X: Integer);
    function GetZoom: Double;
    procedure SetZoom(const Value: Double);
    function BarArea(out Part: TRect): TRect;
    function DragAt(X, Y: Integer): TLfsTimelineDrag;
    procedure Take(Drag: TLfsTimelineDrag);
    procedure DragOn(Sender: TObject);
    procedure Remake;
    procedure DrawMarks;
    procedure DrawRuler;
    procedure DrawBar;
    procedure PlayerChanged(Change: TLfsPlayerChange);
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    procedure CMColorChanged(var Message: TMessage); message CM_COLORCHANGED;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure MouseWheelHandler(var Message: TMessage); override;
    // Pixels from the left of a moment, and the moment there
    function XOf(const At: Int64): Integer;
    function MomentAt(X: Integer): Int64;
    // By a step round the time shown, or round the middle when that is not in view; to the whole recording
    procedure ZoomIn;
    procedure ZoomOut;
    procedure ZoomToFit;
    function CanZoomIn: boolean;
    function CanZoomOut: boolean;
    // 1: the whole recording is in view; at most until some seconds are
    property Zoom: Double read GetZoom write SetZoom;
  published
    property Player: TLfsGamePlayer read FPlayer write SetPlayer;
    // The kinds that have a row, which share the height. Which of them are shown is the Player's Kinds: one of those
    // without a row nobody can switch here
    property Rows: TLfsMomentKinds read FRows write SetRows default LfsAllMoments;
    // Room for the names of the kinds before the rows, 0: none
    property NameWidth: Integer read FNameWidth write SetNameWidth default 126;
    // The ground of the rows, and during a race
    property GroundColor: TColor read FGroundColor write SetGroundColor default $00F8F5F1;
    property RaceColor: TColor read FRaceColor write SetRaceColor default $00F6EAD9;
    property Align;
    property Anchors;
    property Color default clWindow;
    property Constraints;
    property Cursor;
    property Enabled;
    property Font;
    property ParentColor default false;
    property ParentFont;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property Visible;
    property OnKeyDown;
    property OnMouseDown;
    property OnMouseMove;
    property OnMouseUp;
    property OnResize;
  end;

  TLfsMomentList = class(TListBox, ILfsPlayerView)
  private
    FPlayer: TLfsGamePlayer;
    FHeld: Integer; // times Hold was called: nothing is painted
    procedure SetPlayer(const Value: TLfsGamePlayer);
    function Rows: TList;
    function Row(Index: Integer): TLfsMoment;
    procedure Hold;
    procedure Release;
    procedure FitRows;
    procedure ShowRows(Anew: boolean = true);
    procedure Follow;
    procedure Select(Index: Integer);
    procedure PlayerChanged(Change: TLfsPlayerChange);
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    procedure WMSize(var Message: TWMSize); message WM_SIZE;
  protected
    procedure WndProc(var Message: TMessage); override;
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure ResetContent; override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState); override;
    procedure Click; override;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Player: TLfsGamePlayer read FPlayer write SetPlayer;
    property ItemHeight stored false; // the Font's
    property Style default lbVirtualOwnerDraw; // the rows are the player's, not Items
  end;

implementation

const
  Edge = 6; // over the rows and under them, without a recording
  EdgeRight = 12;
  RulerHeight = 33; // the races, under them the times, then the ticks
  BarHeight = 10; // of the zoom bar, and what is over and under it
  BarOver = 4;
  BarUnder = 4;
  EndWidth = 8; // of the bar's part in view, to drag it by
  MarkWidth = 2;
  LineHead = 5; // pixels, half as wide as the time shown is at its top
  Least = 10.0 * LfsTicks; // in view at the highest zoom

{ TLfsTimeline }

constructor TLfsTimeline.Create(AOwner: TComponent);
begin
  inherited;
  FMarks := TBitmap.Create;
  FBuffer := TBitmap.Create;
  FFrames := TLfsFrameTimer.Create(DragOn);
  FRows := LfsAllMoments;
  FNameWidth := 126;
  FGroundColor := $00F8F5F1;
  FRaceColor := $00F6EAD9;
  FWhole := 1;
  Width := 400;
  Height := 178;
end;

destructor TLfsTimeline.Destroy;
begin
  FreeAndNil(FFrames);
  Player := nil;
  FreeAndNil(FMarks);
  FreeAndNil(FBuffer);
  inherited;
end;

procedure TLfsTimeline.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FPlayer) then
    begin
      FPlayer := nil;
      Take(tdNone);
      Remake;
    end;
end;

procedure TLfsTimeline.SetPlayer(const Value: TLfsGamePlayer);
begin
  if Value = FPlayer then exit;
  TLfsGamePlayer.Link(Self, FPlayer, Value);
  if Assigned(FPlayer) then PlayerChanged(pcRecording) else Remake;
end;

procedure TLfsTimeline.SetRows(const Value: TLfsMomentKinds);
begin
  if Value = FRows then exit;
  FRows := Value;
  Remake;
end;

procedure TLfsTimeline.SetNameWidth(const Value: Integer);
begin
  if LfsChange(FNameWidth, Max(Value, 0)) then Remake;
end;

procedure TLfsTimeline.SetGroundColor(const Value: TColor);
begin
  if LfsChange(FGroundColor, Value) then Remake;
end;

procedure TLfsTimeline.SetRaceColor(const Value: TColor);
begin
  if LfsChange(FRaceColor, Value) then Remake;
end;

procedure TLfsTimeline.CMFontChanged(var Message: TMessage);
begin
  inherited;
  Remake;
end;

procedure TLfsTimeline.CMColorChanged(var Message: TMessage);
begin
  inherited;
  Remake;
end;

procedure TLfsTimeline.PlayerChanged(Change: TLfsPlayerChange);
var
  From: Int64;
  WasWhole: boolean;
begin
  if Change = pcRecording then
    begin
      Take(tdNone);
      FNow := FPlayer.Now;
      Squeeze;
      ZoomToFit;
    end
  else if Change = pcGrown then
    begin
      // The part in view stays, or it is the whole again
      WasWhole := not CanZoomOut;
      From := AtOf(FFrom);
      Squeeze;
      if WasWhole then ZoomToFit else SetView(PlaceOf(From), FLong);
    end
  else if Change = pcShown then
    Remake
  else
    begin
      Follow;
      if XOf(FNow) = FLineX then exit;
      InvalidateLine(FLineX);
      InvalidateLine(XOf(FNow));
    end;
end;

// The line of the time shown, alone, where it is at X
procedure TLfsTimeline.InvalidateLine(X: Integer);
var
  Strip: TRect;
begin
  if not HandleAllocated then exit;
  Strip := Rect(X - LineHead - 1, 0, X + LineHead + 2, ClientHeight);
  InvalidateRect(Handle, @Strip, false);
end;

// Everything but the time shown is drawn anew
procedure TLfsTimeline.Remake;
begin
  FMade := false;
  if not (csDestroying in ComponentState) then Invalidate;
end;

{ Its places }

function TLfsTimeline.IsOpen: boolean;
begin
  Result := Assigned(FPlayer) and (FPlayer.FileName <> '');
end;

function TLfsTimeline.RowsTop: Integer;
begin
  if IsOpen then Result := RulerHeight else Result := Edge;
end;

// What the ruler and the bar leave, all of it without a recording, as in the IDE: neither is drawn then
function TLfsTimeline.RowsHeight: Integer;
begin
  Result := ClientHeight - RowsTop;
  if IsOpen then Dec(Result, BarOver + BarHeight + BarUnder) else Dec(Result, Edge);
  Result := Max(Result, 0);
end;

// How many there are, or of the kinds before one
function TLfsTimeline.RowCount(Before: Integer): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 0 to Before - 1 do
    if TLfsMomentKind(i) in FRows then Inc(Result);
end;

// Nothing for a kind without one
function TLfsTimeline.RowArea(Kind: TLfsMomentKind): TRect;
var
  Before, Count: Integer;
begin
  Result := Rect(0, 0, 0, 0);
  if not (Kind in FRows) then exit;
  Before := RowCount(Ord(Kind));
  Count := RowCount;
  Result := Rect(0, RowsTop + RowsHeight * Before div Count, ClientWidth, RowsTop + RowsHeight * (Before + 1) div Count);
end;

// The bar of marks in a row: a little apart from the next, less in a low one
function TLfsTimeline.BarOf(const Row: TRect; Left, Right: Integer): TRect;
var
  Height: Integer;
begin
  Height := Row.Bottom - Row.Top;
  Result := Rect(Left, Row.Top + Min(2, Height div 6), Right, Row.Bottom - Min(4, Height div 4));
end;

// Pixels of the part in view
function TLfsTimeline.Span: Integer;
begin
  Result := Max(ClientWidth - FNameWidth - EdgeRight, 1);
end;

function TLfsTimeline.XOf(const At: Int64): Integer;
begin
  Result := FNameWidth;
  if Assigned(FPlayer) and (FLong > 0) then Result := FNameWidth + Round((PlaceOf(At) - FFrom) / FLong * Span);
end;

function TLfsTimeline.MomentAt(X: Integer): Int64;
begin
  Result := 0;
  if Assigned(FPlayer) then Result := AtOf(FFrom + (X - FNameWidth) / Span * FLong);
end;

// The zoom bar, as wide as the whole recording, and the Part of it in view, which stays wide enough for its ends
function TLfsTimeline.BarArea(out Part: TRect): TRect;
var
  Middle, Half: Double;
begin
  Result := Bounds(FNameWidth, ClientHeight - BarUnder - BarHeight, Span, BarHeight);
  Middle := (FFrom + FLong / 2) / FWhole * Span;
  Half := Max(FLong / FWhole * Span / 2, 1.5 * EndWidth);
  Part := Rect(Result.Left + Max(Round(Middle - Half), 0), Result.Top, Result.Left + Min(Round(Middle + Half), Span), Result.Bottom);
end;

// What a press there drags
function TLfsTimeline.DragAt(X, Y: Integer): TLfsTimelineDrag;
var
  Bar, Part: TRect;
begin
  Result := tdNone;
  if not IsOpen or (X < FNameWidth - 4) then exit;
  Bar := BarArea(Part);
  if Y < Bar.Top - BarOver then
    Result := tdTime
  else if Abs(X - Part.Left - EndWidth div 2) <= EndWidth div 2 then
    Result := tdStart
  else if Abs(X - Part.Right + EndWidth div 2) <= EndWidth div 2 then
    Result := tdFinish
  else
    Result := tdView;
end;

{ The part in view }

// Each gap to the same size, a small part of all the others
procedure TLfsTimeline.Squeeze;
const
  Share = 0.02; // of a gap ...
  Shares = 0.2; // ... and of all at most
var
  Gap: TLfsRecordedGap;
  Size: Double;
  i: Integer;
begin
  FWhole := FPlayer.Last - FPlayer.First;
  SetLength(FGaps, FPlayer.GapCount);
  for i := 0 to High(FGaps) do
    begin
      Gap := FPlayer.Gaps[i];
      FGaps[i].From := Gap.From - FPlayer.First;
      FGaps[i].Till := Gap.Till - FPlayer.First;
      FWhole := FWhole - (Gap.Till - Gap.From);
    end;
  Size := FWhole * Min(Share, Shares / Max(Length(FGaps), 1));
  FWhole := 0;
  for i := 0 to High(FGaps) do
    begin
      FGaps[i].Size := Min(Size, FGaps[i].Till - FGaps[i].From);
      FGaps[i].Place := FGaps[i].From - FWhole;
      FWhole := FWhole + FGaps[i].Till - FGaps[i].From - FGaps[i].Size;
    end;
  FWhole := Max(FPlayer.Last - FPlayer.First - FWhole, 1);
end;

function TLfsTimeline.PlaceOf(const At: Int64): Double;
var
  i: Integer;
begin
  Result := At - FPlayer.First;
  for i := High(FGaps) downto 0 do
    with FGaps[i] do
      if Result >= Till then
        begin
          Result := Place + Size + Result - Till;
          exit;
        end
      else if Result > From then
        begin
          Result := Place + (Result - From) / (Till - From) * Size;
          exit;
        end;
end;

// The other way round
function TLfsTimeline.AtOf(const Place: Double): Int64;
var
  From: Double;
  i: Integer;
begin
  From := Place;
  for i := High(FGaps) downto 0 do
    if Place >= FGaps[i].Place + FGaps[i].Size then
      begin
        From := FGaps[i].Till + Place - FGaps[i].Place - FGaps[i].Size;
        break;
      end
    else if Place > FGaps[i].Place then
      begin
        From := FGaps[i].From + (Place - FGaps[i].Place) / FGaps[i].Size * (FGaps[i].Till - FGaps[i].From);
        break;
      end;
  Result := FPlayer.First + Round(From);
end;

// Within the recording, no shorter than Least
procedure TLfsTimeline.SetView(From, Long: Double);
begin
  FLong := EnsureRange(Long, Min(Least, FWhole), FWhole);
  FFrom := EnsureRange(From, 0, FWhole - FLong);
  Remake;
end;

function TLfsTimeline.GetZoom: Double;
begin
  if IsOpen then Result := FWhole / FLong else Result := 1;
end;

// Zoomed to Value with the moment at X staying there
procedure TLfsTimeline.ZoomAt(const Value: Double; X: Integer);
var
  Share, Long: Double;
begin
  if not IsOpen or (Value <= 0) then exit;
  Share := EnsureRange((X - FNameWidth) / Span, 0, 1);
  Long := EnsureRange(FWhole / Value, Min(Least, FWhole), FWhole);
  SetView(FFrom + Share * (FLong - Long), Long);
end;

procedure TLfsTimeline.SetZoom(const Value: Double);
var
  X: Integer;
begin
  if not IsOpen then exit;
  X := XOf(FPlayer.Now);
  if (X < FNameWidth) or (X > FNameWidth + Span) then X := FNameWidth + Span div 2;
  ZoomAt(Value, X);
end;

procedure TLfsTimeline.ZoomIn;
begin
  Zoom := Zoom * LfsZoomStep;
end;

procedure TLfsTimeline.ZoomOut;
begin
  Zoom := Zoom / LfsZoomStep;
end;

procedure TLfsTimeline.ZoomToFit;
begin
  SetView(0, FWhole);
end;

function TLfsTimeline.CanZoomIn: boolean;
begin
  Result := IsOpen and (FLong > Min(Least, FWhole));
end;

function TLfsTimeline.CanZoomOut: boolean;
begin
  Result := IsOpen and (FLong < FWhole);
end;

// The time shown left the view: it turns the page while it plays, is dragged along at its edge, else it comes to the
// middle. Where the user has moved to another part while it plays, that one stays
procedure TLfsTimeline.Follow;

  function InView(const At: Double): boolean;
  begin
    Result := (At >= FFrom) and (At <= FFrom + FLong);
  end;

var
  Was, Now: Double;
begin
  Was := PlaceOf(FNow);
  FNow := FPlayer.Now;
  Now := PlaceOf(FNow);
  if InView(Now) then exit;
  if FDrag = tdTime then
    if Now < FFrom then SetView(Now, FLong) else SetView(Now - FLong, FLong)
  else if not FPlayer.Playing then
    SetView(Now - FLong / 2, FLong)
  else if InView(Was) then
    SetView(Now - FLong / 20, FLong);
end;

{ Drawing }

// GroundColor or RaceColor, Shade towards the texts' end. Where Color is dark a light one of them is only a tint of it
function TLfsTimeline.BarColor(OfRace: boolean; Shade: Single): TColor;
const
  Tints: array[boolean] of Single = (0.05, 0.2); // by OfRace
  Ends: array[boolean] of TColor = (clBlack, clWhite); // by whether Color is dark
begin
  if OfRace then Result := FRaceColor else Result := FGroundColor;
  if LfsIsDark(Color) and not LfsIsDark(Result) then Result := LfsBlendColor(Color, Result, Tints[OfRace]);
  Result := LfsBlendColor(Result, Ends[LfsIsDark(Color)], Shade);
end;

procedure TLfsTimeline.DrawMarks;
var
  Kind: TLfsMomentKind;
  Moment: TLfsMoment;
  Race: TLfsRecordedRace;
  Area, Bar, Box: TRect;
  Name: string;
  Bottom, Left, Right, Size, i: Integer;
  View: HRGN;
  Named: boolean;
begin
  FMade := true;
  FMarks.Width := ClientWidth;
  FMarks.Height := ClientHeight;
  Bottom := RowsTop + RowsHeight;
  with FMarks.Canvas do
    begin
      Font := Self.Font;
      Brush.Color := Self.Color;
      FillRect(Rect(0, 0, FMarks.Width, FMarks.Height));
      // Names that have no room would run into each other: those of all rows are left out
      Named := RowsHeight div Max(RowCount, 1) >= TextHeight('A') - 5;
      for Kind := Low(Kind) to High(Kind) do
        begin
          if not (Kind in FRows) then continue;
          Area := RowArea(Kind);
          Brush.Style := bsSolid;
          Brush.Color := BarColor(false);
          Bar := BarOf(Area, FNameWidth, FMarks.Width - EdgeRight);
          FillRect(Bar);
          if FNameWidth = 0 then continue;
          // A box in the colour of its marks, filled while they are shown
          Size := Min(10, Bar.Bottom - Bar.Top);
          Box := Bounds(10, (Bar.Top + Bar.Bottom - Size) div 2, Size, Size);
          Pen.Color := LfsMomentColors[Kind];
          if (FPlayer = nil) or (Kind in FPlayer.Kinds) then Brush.Color := LfsMomentColors[Kind] else Brush.Color := Self.Color;
          Rectangle(Box.Left, Box.Top, Box.Right, Box.Bottom);
          Brush.Style := bsClear;
          if (FPlayer = nil) or (Kind in FPlayer.Kinds) then Font.Color := Self.Font.Color else Font.Color := clGrayText;
          if Named then TextOut(26, (Box.Top + Box.Bottom - TextHeight('A')) div 2, LfsMomentNames[Kind]);
        end;
      if not IsOpen then exit;
      // What is before or after the part in view is cut off
      View := CreateRectRgn(FNameWidth - 1, 0, FNameWidth + Span + 1, FMarks.Height);
      SelectClipRgn(Handle, View);
      DeleteObject(View);
      Font.Color := clGrayText;
      for i := 0 to FPlayer.Races.Count - 1 do
        begin
          Race := TLfsRecordedRace(FPlayer.Races[i]);
          Left := XOf(Race.Start);
          Right := XOf(Race.Finish);
          if (Right < FNameWidth) or (Left > FNameWidth + Span) then continue;
          Brush.Style := bsSolid;
          Brush.Color := BarColor(true);
          for Kind := Low(Kind) to High(Kind) do
            FillRect(BarOf(RowArea(Kind), Left, Right));
          // Where one begins, so that two behind one another are two
          Pen.Color := clBtnShadow;
          MoveTo(Left, 1);
          LineTo(Left, Bottom);
          // Its name behind that, in the part in view
          Brush.Style := bsClear;
          Left := Max(Left, FNameWidth) + 4;
          Right := Min(Right, FNameWidth + Span);
          Name := Format('%s, %s', [Race.Track, Race.Text]);
          if TextWidth(Name) > Right - Left then Name := Race.Track;
          if TextWidth(Name) <= Right - Left then TextOut(Left, 0, Name);
        end;
      Brush.Style := bsSolid;
      Brush.Color := Self.Color;
      for i := 0 to FPlayer.GapCount - 1 do
        for Kind := Low(Kind) to High(Kind) do
          FillRect(BarOf(RowArea(Kind), XOf(FPlayer.Gaps[i].From), XOf(FPlayer.Gaps[i].Till)));
      for i := 0 to FPlayer.ShownMoments.Count - 1 do
        begin
          Moment := TLfsMoment(FPlayer.ShownMoments[i]);
          Left := XOf(Moment.At) - MarkWidth div 2;
          if (Left < FNameWidth - MarkWidth) or (Left > FNameWidth + Span) then continue;
          Brush.Color := LfsMomentColors[Moment.Kind];
          FillRect(BarOf(RowArea(Moment.Kind), Left, Left + MarkWidth));
        end;
      SelectClipRgn(Handle, 0);
      Font.Color := Self.Font.Color;
      DrawRuler;
      DrawBar;
    end;
end;

// The time of day, at as many whole times as have room, with ticks between; none in a gap
procedure TLfsTimeline.DrawRuler;
const
  Steps: array[0..13] of record Seconds, Parts: Integer; end = ((Seconds: 1; Parts: 5), (Seconds: 2; Parts: 4),
    (Seconds: 5; Parts: 5), (Seconds: 10; Parts: 5), (Seconds: 30; Parts: 6), (Seconds: 60; Parts: 6),
    (Seconds: 120; Parts: 4), (Seconds: 300; Parts: 5), (Seconds: 600; Parts: 5), (Seconds: 900; Parts: 3),
    (Seconds: 1800; Parts: 6), (Seconds: 3600; Parts: 6), (Seconds: 7200; Parts: 4), (Seconds: 14400; Parts: 4));
  Room = 64; // pixels of a time
  Tick = 6; // pixels, and of one between
  SmallTick = 3;
var
  Long, First: Double;
  Start, Stop, At: Int64;
  Step, Left, Bottom, Written, i, n, k: Integer;
  Name: string;
begin
  Long := FLong / LfsTicks;
  i := 0;
  while (i < High(Steps)) and (Steps[i].Seconds / Max(Long, 1) * Span < Room) do
    Inc(i);
  Step := Steps[i].Seconds;
  Start := AtOf(FFrom);
  Stop := AtOf(FFrom + FLong);
  // From the view's beginning to the last of them before it, or at it
  First := Frac(FPlayer.Date(Start)) * SecsPerDay;
  First := Floor(First / Step + 0.001) * Step - First;
  Bottom := RowsTop - 1;
  with FMarks.Canvas do
    begin
      Brush.Style := bsClear;
      Pen.Color := clBtnShadow;
      n := 0;
      Written := 0; // from there on no time is written yet
      repeat
        At := Start + Round((First + n * Step / Steps[i].Parts) * LfsTicks);
        for k := 0 to FPlayer.GapCount - 1 do
          if (FPlayer.Gaps[k].From < At) and (At < FPlayer.Gaps[k].Till) then
            begin
              n := Ceil(((FPlayer.Gaps[k].Till - Start) / LfsTicks - First) * Steps[i].Parts / Step);
              At := Start + Round((First + n * Step / Steps[i].Parts) * LfsTicks);
            end;
        if At > Stop then break;
        Left := XOf(At);
        if Left >= FNameWidth then
          begin
            MoveTo(Left, Bottom);
            if n mod Steps[i].Parts <> 0 then
              LineTo(Left, Bottom - SmallTick)
            else
              begin
                LineTo(Left, Bottom - Tick);
                if Step < 60 then Name := 'hh:nn:ss' else Name := 'hh:nn';
                Name := FormatDateTime(Name, FPlayer.Date(At) + 0.1 / SecsPerDay);
                Dec(Left, TextWidth(Name) div 2);
                if Left >= Written then
                  begin
                    TextOut(Left, Bottom - Tick - TextHeight(Name), Name);
                    Written := Left + TextWidth(Name) + 6;
                  end;
              end;
          end;
        Inc(n);
      until false;
    end;
end;

procedure TLfsTimeline.DrawBar;
const
  Shade = 0.25; // of the part in view, stronger than the ground of a race; its ends more
  EndShade = 0.55;
var
  Bar, Part: TRect;

  procedure Fill(const R: TRect; Color: TColor);
  begin
    FMarks.Canvas.Pen.Color := Color;
    FMarks.Canvas.Brush.Color := Color;
    FMarks.Canvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, BarHeight, BarHeight);
  end;

begin
  FMarks.Canvas.Brush.Style := bsSolid;
  Bar := BarArea(Part);
  Fill(Bar, BarColor(false));
  Fill(Part, BarColor(true, Shade));
  Fill(Bounds(Part.Left, Part.Top, EndWidth, BarHeight), BarColor(true, EndShade));
  Fill(Bounds(Part.Right - EndWidth, Part.Top, EndWidth, BarHeight), BarColor(true, EndShade));
end;

// The time shown hangs from the ruler, through the rows. It never is without its line, as it would be for a moment when
// that was drawn in the window
procedure TLfsTimeline.Paint;
var
  X, Y: Integer;
  Part: TRect; // to be painted: a strip or two while only the line moves
begin
  if not FMade or (FMarks.Width <> ClientWidth) or (FMarks.Height <> ClientHeight) then DrawMarks;
  FBuffer.Width := FMarks.Width;
  FBuffer.Height := FMarks.Height;
  Part := Canvas.ClipRect;
  FBuffer.Canvas.CopyRect(Part, FMarks.Canvas, Part);
  X := XOf(FNow);
  FLineX := X;
  if IsOpen and (X >= FNameWidth) and (X <= FNameWidth + Span) then
    with FBuffer.Canvas do
      begin
        Y := RowsTop - 2 * LineHead;
        Pen.Color := clWindowText;
        Brush.Color := clWindowText;
        Polygon([Point(X - LineHead, Y), Point(X + LineHead, Y), Point(X + LineHead, Y + 3), Point(X, Y + 3 + LineHead),
          Point(X - LineHead, Y + 3)]);
        MoveTo(X, Y);
        LineTo(X, RowsTop + RowsHeight);
      end;
  Canvas.CopyRect(Part, FBuffer.Canvas, Part);
end;

{ Mouse and keys }

// What the mouse drags from now on
procedure TLfsTimeline.Take(Drag: TLfsTimelineDrag);
const
  FrameRate = 60;
begin
  FDrag := Drag;
  FMoved := false;
  if FFrames = nil then exit;
  if Drag = tdNone then FFrames.FrameRate := 0 else FFrames.FrameRate := FrameRate;
end;

// Once a refresh of the screen, to where the mouse is by then: one of many reports has its next move ready before the last
// one is worked off, so by its moves more would be done than can be seen, and nothing be painted, as Windows does that
// only when no message waits. All that follows the time is painted, the map and the lists too
procedure TLfsTimeline.DragOn(Sender: TObject);
var
  Moved, Stop: Double;
begin
  if not FMoved or (FDrag = tdNone) or not IsOpen then exit;
  FMoved := false;
  Moved := (FMouseX - FDragX) / Span * FWhole;
  case FDrag of
    tdTime: FPlayer.MoveTo(MomentAt(FMouseX));
    tdView: SetView(FDragFrom + Moved, FDragLong);
    tdStart:
      begin
        // Its other end stays
        Stop := FDragFrom + FDragLong;
        Moved := EnsureRange(FDragFrom + Moved, 0, Max(Stop - Least, 0));
        SetView(Moved, Stop - Moved);
      end;
    tdFinish: SetView(FDragFrom, EnsureRange(FDragLong + Moved, 0, FWhole - FDragFrom));
  end;
  if FDrag = tdTime then LfsPaintWindows else Update;
end;

procedure TLfsTimeline.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Kind: TLfsMomentKind;
  Area: TRect;
begin
  inherited;
  if (Button <> mbLeft) or (FPlayer = nil) then exit;
  Take(DragAt(X, Y));
  if FDrag = tdNone then
    begin
      // No drag begins at a name
      MouseCapture := false;
      for Kind := Low(Kind) to High(Kind) do
        if PtInRect(RowArea(Kind), Point(X, Y)) then
          if Kind in FPlayer.Kinds then FPlayer.Kinds := FPlayer.Kinds - [Kind] else FPlayer.Kinds := FPlayer.Kinds + [Kind];
      exit;
    end;
  if FDrag = tdTime then
    begin
      FPlayer.MoveTo(MomentAt(X));
      exit;
    end;
  if ssDouble in Shift then
    begin
      Take(tdNone);
      ZoomToFit;
      exit;
    end;
  BarArea(Area);
  // Beside the part in view: that comes there
  if (FDrag = tdView) and ((X < Area.Left) or (X >= Area.Right)) then
    SetView((X - FNameWidth) / Span * FWhole - FLong / 2, FLong);
  FDragX := X;
  FDragFrom := FFrom;
  FDragLong := FLong;
end;

procedure TLfsTimeline.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if (FDrag <> tdNone) and not ((ssLeft in Shift) and MouseCapture) then Take(tdNone);
  if FDrag = tdNone then
    begin
      if DragAt(X, Y) in [tdStart, tdFinish] then Cursor := crSizeWE else Cursor := crDefault;
      exit;
    end;
  FMouseX := X;
  FMoved := true;
end;

procedure TLfsTimeline.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button <> mbLeft then exit;
  // To the last place, for which no refresh came yet
  DragOn(nil);
  Take(tdNone);
end;

// The wheel over it is its own (the form gives it to the focused control otherwise)
procedure TLfsTimeline.MouseWheelHandler(var Message: TMessage);
begin
  Message.Result := Perform(CM_MOUSEWHEEL, Message.WParam, Message.LParam);
end;

// Ctrl: zoomed round the mouse; else along the time, an eighth of the view a notch
function TLfsTimeline.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result or not IsOpen then exit;
  if ssCtrl in Shift then
    ZoomAt(Zoom * Power(LfsZoomStep, WheelDelta / LfsWheelNotch), ScreenToClient(MousePos).X)
  else
    SetView(FFrom - FLong * WheelDelta / LfsWheelNotch / 8, FLong);
  Result := true;
end;

procedure TLfsTimeline.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  case LfsZoomKey(Key, Shift + [ssCtrl]) of
    zcIn: ZoomIn;
    zcOut: ZoomOut;
    zcFit: ZoomToFit;
  else
    exit;
  end;
  Key := 0;
end;

{ TLfsMomentList }

constructor TLfsMomentList.Create(AOwner: TComponent);
begin
  inherited;
  Style := lbVirtualOwnerDraw;
  // All rows at once, not one after the other
  DoubleBuffered := true;
end;

// The VCL clears Items as Style is set, by a window, which there cannot be before the list has a parent
procedure TLfsMomentList.ResetContent;
begin
  if HandleAllocated then inherited;
end;

// Before the window is made: it asks for the height then
procedure TLfsMomentList.CreateParams(var Params: TCreateParams);
begin
  FitRows;
  inherited;
end;

procedure TLfsMomentList.CreateWnd;
begin
  inherited;
  ShowRows;
end;

procedure TLfsMomentList.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FPlayer) then
    begin
      FPlayer := nil;
      if not (csDestroying in ComponentState) then ShowRows;
    end;
end;

procedure TLfsMomentList.SetPlayer(const Value: TLfsGamePlayer);
begin
  if Value = FPlayer then exit;
  TLfsGamePlayer.Link(Self, FPlayer, Value);
  ShowRows;
end;

procedure TLfsMomentList.CMFontChanged(var Message: TMessage);
begin
  inherited;
  FitRows;
end;

procedure TLfsMomentList.FitRows;
const
  Apart = 4; // pixels between the texts of two rows
begin
  ItemHeight := LfsFontHeight(Font) + Apart;
end;

function TLfsMomentList.Rows: TList;
begin
  if FPlayer = nil then Result := nil else Result := FPlayer.ShownMoments;
end;

function TLfsMomentList.Row(Index: Integer): TLfsMoment;
begin
  Result := TLfsMoment(Rows.Items[Index]);
end;

procedure TLfsMomentList.PlayerChanged(Change: TLfsPlayerChange);
begin
  if Change in [pcRecording, pcGrown, pcShown] then ShowRows(Change <> pcGrown) else Follow;
end;

// Rows that come and scroll in steps are painted once, at Release. A window that is not shown would be by WM_SETREDRAW
procedure TLfsMomentList.Hold;
begin
  if Showing and (FHeld = 0) then Perform(WM_SETREDRAW, 0, 0);
  Inc(FHeld);
end;

procedure TLfsMomentList.Release;
begin
  Dec(FHeld);
  if not Showing or (FHeld > 0) then exit;
  Perform(WM_SETREDRAW, 1, 0);
  RedrawWindow(Handle, nil, 0, RDW_INVALIDATE or RDW_FRAME);
end;

// Not Anew: there are more of them behind the same ones, which stay where they are
procedure TLfsMomentList.ShowRows(Anew: boolean);
var
  Top, Chosen: Integer;
begin
  // Only a virtual list has a Count
  if not HandleAllocated or (Style <> lbVirtualOwnerDraw) then exit;
  Top := TopIndex;
  Chosen := ItemIndex;
  Hold;
  try
    if Rows = nil then Count := 0 else Count := Rows.Count;
    if Anew then
      begin
        ItemIndex := -1;
        TopIndex := 0;
      end
    else
      begin
        ItemIndex := Chosen;
        TopIndex := Top;
      end;
    Follow;
  finally
    Release;
  end;
end;

// The last row up to the time shown is selected, unless one of the same moment is. Not while the mouse selects one
procedure TLfsMomentList.Follow;
var
  Place: Integer;
begin
  if (Rows = nil) or not HandleAllocated or (GetCapture = Handle) then exit;
  // A contact stays the one that is looked at, also in the seconds before it
  if Assigned(FPlayer.Contact) then Place := Rows.IndexOf(FPlayer.Contact)
  else Place := LfsMomentAt(Rows, FPlayer.Now);
  if (Place >= 0) and (ItemIndex >= 0) and (Row(ItemIndex).At = Row(Place).At) then exit;
  Select(Place);
end;

// The row selected and whole in sight, -1: none
procedure TLfsMomentList.Select(Index: Integer);
var
  Top, Place: Integer;
begin
  Top := TopIndex;
  Place := Top;
  if Index >= 0 then Place := Max(Min(Top, Index), Index - Max(ClientHeight div ItemHeight, 1) + 1);
  if Place <> Top then Hold;
  try
    ItemIndex := Index;
    if Place <> Top then TopIndex := Place;
  finally
    if Place <> Top then Release;
  end;
end;

// The user selected a row, or clicked the selected one again: a contact that was looked at to its end is shown once more
procedure TLfsMomentList.Click;
begin
  inherited;
  if (Rows = nil) or (ItemIndex < 0) then exit;
  Select(ItemIndex);
  if (Row(ItemIndex) <> FPlayer.Contact) or not FPlayer.Playing then FPlayer.ShowMoment(Row(ItemIndex));
end;

// A text that is cut ends elsewhere at another width, and Windows has only what is uncovered painted
procedure TLfsMomentList.WMSize(var Message: TWMSize);
begin
  inherited;
  Invalidate;
end;

// Windows scrolls by itself to a row that is cut at the edge, or beyond it: row by row in the window
procedure TLfsMomentList.WndProc(var Message: TMessage);
var
  Scrolls: boolean;
begin
  Scrolls := (Message.Msg = WM_LBUTTONDOWN) or (Message.Msg = WM_KEYDOWN);
  if Scrolls then Hold;
  try
    inherited;
  finally
    if Scrolls then Release;
  end;
end;

// The ground is the brush's, as the VCL set it: Color, the selection's, or none when a program's look has drawn it
procedure TLfsMomentList.DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState);
const
  Left = 4; // pixels before the dot
  Dot = 8;
  Gap = 8; // behind the dot, and behind the time
var
  Moment: TLfsMoment;
  Ground: TBrush;
  Middle: Integer;
begin
  if Assigned(OnDrawItem) then
    begin
      inherited;
      exit;
    end;
  Canvas.FillRect(Rect);
  // Fewer rows than Windows still knows of
  if (Rows = nil) or (Index >= Rows.Count) then exit;
  Moment := Row(Index);
  Inc(Rect.Left, Left);
  Ground := TBrush.Create;
  try
    Ground.Assign(Canvas.Brush);
    Canvas.Brush.Color := LfsMomentColors[Moment.Kind];
    Canvas.Pen.Color := LfsMomentColors[Moment.Kind];
    Middle := (Rect.Top + Rect.Bottom - Dot) div 2;
    Canvas.RoundRect(Rect.Left, Middle, Rect.Left + Dot, Middle + Dot, 4, 4);
    Canvas.Brush.Assign(Ground);
  finally
    Ground.Free;
  end;
  Inc(Rect.Left, Dot + Gap);
  LfsDrawRowText(Canvas, FormatDateTime('hh:nn:ss', FPlayer.Date(Moment.At)), Rect);
  // As wide for each time
  Inc(Rect.Left, Canvas.TextWidth('00:00:00') + Gap + Gap);
  LfsDrawRowText(Canvas, Moment.Text, Rect);
end;

end.
