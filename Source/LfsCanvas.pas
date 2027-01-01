{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsCanvas;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Classes, SysUtils, Math, Graphics, Controls, LfsTypes, LfsPath;

type
  TLfsCanvasClass = class of TLfsCanvas;

  TLfsDrawTextAlignment = (
    dtaLeftTop, dtaLeftMiddle, dtaLeftBottom,
    dtaRightTop, dtaRightMiddle, dtaRightBottom,
    dtaTopCenter, dtaBottomCenter, dtaCenter);

  // Shapes of the drawing methods that have a PixelSnap parameter
  TLfsCanvasShape = (cshLine, cshRectangle, cshEllipse);
  TLfsCanvasShapes = set of TLfsCanvasShape;

  // Makes the backend font object of a font (TLfsCanvasFontCache.Get)
  TLfsCanvasFontFactory = function(Font: TFont): TObject of object;

  // Backend font objects keyed by the font attributes, not by the font handle:
  // a freed handle can be reused by a different font. Owns (frees) the objects.
  TLfsCanvasFontCache = class
  private
    FItems: TStringList;
    function Key(Font: TFont): string;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    // The object of the font, made by Factory the first time
    function Get(Font: TFont; Factory: TLfsCanvasFontFactory): TObject;
  end;

  // What was drawn once, kept as a picture (TLfsCanvas.BeginKept)
  TLfsKept = class
  end;

  TLfsCanvas = class
  private
    FFrameInterval: Cardinal;
    FLastFrameTick: Cardinal;
    FCurve: TLfsPointArray; // SmoothCurve: points of the curve
    FCurveAt: TLfsSingleArray; // SmoothCurve: where each is, i + t between Points[i] and Points[i + 1]
    FOpacity: Single;
    FLeft, FRight: TLfsPointArray; // FillRibbon: edges
    FOutline: TLfsPointArray; // FillStrip: polygon of the strip
    function SmoothCurve(const Points: array of TLfsPoint; Count: Integer): Integer;
  protected
    FontCache: TLfsCanvasFontCache;
    FNormals: TLfsPointArray; // offset directions (MiterNormals) of DrawRoad and backends
    FHalfWidths: TLfsSingleArray; // half the width at each point of DrawRoad and backends
    // The shapes whose PixelSnap the backend honours: DrawLine, DrawRectangle and DrawEllipse
    // move them to pixel centres before drawing; none by default
    class function SnappedShapes: TLfsCanvasShapes; virtual;
    // The parts of DrawLine, DrawEllipse and DrawRectangle (snapped already): a shape's
    // inside, and its outline in a pen PenSize wide
    procedure StrokeLine(StartPoint, EndPoint: TLfsPoint; PenSize: single; PenColor: TColor); virtual; abstract;
    procedure FillEllipse(Point: TLfsPoint; RadiusX, RadiusY: single; Color: TColor; Opacity: single); virtual; abstract;
    procedure StrokeEllipse(Point: TLfsPoint; RadiusX, RadiusY, PenSize: single; PenColor: TColor); virtual; abstract;
    procedure FillRectangle(Rect: TLfsRect; Color: TColor); virtual; abstract;
    procedure StrokeRectangle(Rect: TLfsRect; PenSize: single; PenColor: TColor); virtual; abstract;
    // The parts of DrawText: the size of Text in Font, keeping what RenderText needs (the
    // backend's font or text layout); where the text goes, from its aligned top left (the
    // default: there); the text, at Origin, in the font's colour
    function MeasureText(const Text: WideString; Font: TFont): TLfsSize; virtual; abstract;
    function TextOrigin(Point: TLfsPoint; PixelSnap: boolean): TLfsPoint; virtual;
    procedure RenderText(const Text: WideString; Origin: TLfsPoint; Font: TFont); virtual; abstract;
    // Connected straight lines through Points[0..Count-1]; backends with a native
    // polyline override it (proper joins), the default draws them one by one
    procedure DrawLines(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor); virtual;
    // Area Halves[i] to each side of Centers[i] along Normals[i] (DrawRoad); the default fills
    // the strip between its edges (FillStrip)
    procedure FillRibbon(const Centers, Normals: array of TLfsPoint; const Halves: array of Single; Count: Integer; Color: TColor); virtual;
    function AlignPoint(Point: TLfsPoint; Width, Height: Single; Alignment: TLfsDrawTextAlignment): TLfsPoint;
    function PixelSnap(N: single): single; overload;
    function PixelSnap(X, Y: single): TLfsPoint; overload;
    function PixelSnap(Point: TLfsPoint): TLfsPoint; overload;
    function PixelSnap(Rect: TLfsRect): TLfsRect; overload;
    // Minimum milliseconds between throttled repaints (CanInvalidate); 0 = no limit
    property FrameInterval: Cardinal read FFrameInterval write FFrameInterval;
  public
    Control: TCustomControl; // nil for a canvas of something else (TLfsD2DBitmapCanvas)
    constructor Create(Control: TCustomControl); virtual;
    destructor Destroy; override;
    // Unit offset direction at each point of a polyline (its left: the normal of the first and
    // last segments, the mitre of the two segments at a corner (at most MiterLimit long), so
    // offset lines stay parallel; false when all points are the same. Also the 3D view's roads.
    class function MiterNormals(const Points: array of TLfsPoint; Count: Integer; var Normals: TLfsPointArray): boolean;
    procedure BeginPaint(Canvas: TCanvas); virtual;
    procedure EndPaint(Canvas: TCanvas); virtual;
    procedure Resize; virtual;
    function CanInvalidate: boolean; virtual;
    // How much of all that is drawn covers what is under it, 0 to 1 (1 at first), beside the Opacity of a fill
    property Opacity: Single read FOpacity write FOpacity;
    // Whether it draws on its control's window itself (OpenGL, Direct2D) rather than in the DC a paint
    // gives it: such a canvas needs the window for its own (a pixel format, a render target)
    class function DrawsOnWindow: boolean; virtual;
    // Text at Point, placed by Alignment, on a background of FillColor (clNone: none); its size
    function DrawText(const Text: string; Point: TLfsPoint; Font: TFont; FillColor: TColor; Alignment: TLfsDrawTextAlignment; PixelSnap: boolean): TLfsSize; virtual;
    procedure DrawLine(StartPoint, EndPoint: TLfsPoint; PenSize: single; PenColor: TColor; PixelSnap: boolean); virtual;
    // Filled in FillColor and outlined in PenColor; clNone leaves out either
    // FillOpacity (0..1): how much the fill covers what is under it
    procedure DrawEllipse(Point: TLfsPoint; RadiusX, RadiusY: single; PenSize: single; PenColor: TColor; FillColor: TColor; PixelSnap: boolean; FillOpacity: single = 1); virtual;
    procedure DrawRectangle(Rect: TLfsRect; PenSize: single; PenColor: TColor; FillColor: TColor; PixelSnap: boolean); virtual;
    procedure Clear(FillColor: TColor); virtual; abstract;
    // Line through Points[0..Count-1]; Smooth: a curve through them instead of corners
    // (Catmull-Rom spline as cubic Bezier curves), the same in every backend
    procedure DrawPolyline(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor; Smooth: boolean);
    // Filled road along the smooth curve through Points[0..Count-1], Widths[i] wide at
    // Points[i] (pixels), the width changing smoothly between them
    procedure DrawRoad(const Points: array of TLfsPoint; const Widths: array of Single; Count: Integer; Color: TColor);
    // Area between two lines, Left[i] across from Right[i], Opacity (0..1) how much it covers
    // what is under it; the default fills its outline (FillPolygon), backends with strips
    // override it
    procedure FillStrip(const Left, Right: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single = 1); virtual;
    // Filled polygon, nonzero winding (a strip folding over itself stays filled); backends
    // that use the default FillStrip implement it
    procedure FillPolygon(const Points: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single = 1); virtual;
    // What is drawn until EndKept, inside Area, goes into a picture, and not on the canvas; false when it cannot be made, as
    // with a canvas that has none (the default)
    function BeginKept(const Area: TLfsRect): boolean; virtual;
    // nil when it failed; the caller frees it
    function EndKept: TLfsKept; virtual;
    // Where it was drawn; false for one of another canvas
    function DrawKept(Kept: TLfsKept): boolean; virtual;
  end;

implementation

{ TLfsCanvasFontCache }

constructor TLfsCanvasFontCache.Create;
begin
  inherited;
  FItems := TStringList.Create;
  FItems.Sorted := true;
end;

destructor TLfsCanvasFontCache.Destroy;
begin
  Clear;
  FItems.Free;
  inherited;
end;

procedure TLfsCanvasFontCache.Clear;
var
  i: Integer;
begin
  for i := 0 to FItems.Count - 1 do
    FItems.Objects[i].Free;
  FItems.Clear;
end;

function TLfsCanvasFontCache.Key(Font: TFont): string;
begin
  Result := Format('%s|%d|%d|%d', [Font.Name, Font.Height, Byte(Font.Style), Font.Charset]);
end;

function TLfsCanvasFontCache.Get(Font: TFont; Factory: TLfsCanvasFontFactory): TObject;
var
  FontKey: string;
  Index: Integer;
begin
  FontKey := Key(Font);
  if FItems.Find(FontKey, Index) then
    Result := FItems.Objects[Index]
  else
    begin
      Result := Factory(Font);
      FItems.AddObject(FontKey, Result);
    end;
end;

{ TLfsCanvas }

constructor TLfsCanvas.Create(Control: TCustomControl);
begin
  inherited Create;
  self.Control := Control;
  if Assigned(Control) then Control.DoubleBuffered := false;
  FontCache := TLfsCanvasFontCache.Create;
  FOpacity := 1;
  // A canvas that draws on the window paints at once, not through the VCL's buffer: its
  // repaints while panning are throttled to approximately 33 fps
  if DrawsOnWindow then
    FFrameInterval := 30;
end;

destructor TLfsCanvas.Destroy;
begin
  FontCache.Free;
  inherited;
end;

procedure TLfsCanvas.BeginPaint(Canvas: TCanvas);
begin
end;

procedure TLfsCanvas.EndPaint(Canvas: TCanvas);
begin
end;

procedure TLfsCanvas.Resize;
begin
end;

class function TLfsCanvas.DrawsOnWindow: boolean;
begin
  Result := false;
end;

class function TLfsCanvas.SnappedShapes: TLfsCanvasShapes;
begin
  Result := [];
end;

function TLfsCanvas.CanInvalidate: boolean;
var
  Tick: Cardinal;
begin
  if FFrameInterval = 0 then
    begin
      Result := true;
      exit;
    end;
  Tick := GetTickCount;
  Result := Tick - FLastFrameTick >= FFrameInterval;
  if Result then FLastFrameTick := Tick;
end;

procedure TLfsCanvas.DrawLine(StartPoint, EndPoint: TLfsPoint; PenSize: single; PenColor: TColor; PixelSnap: boolean);
begin
  if PixelSnap and (cshLine in SnappedShapes) then
    begin
      StartPoint := self.PixelSnap(StartPoint);
      EndPoint := self.PixelSnap(EndPoint);
    end;
  StrokeLine(StartPoint, EndPoint, PenSize, PenColor);
end;

procedure TLfsCanvas.DrawEllipse(Point: TLfsPoint; RadiusX, RadiusY, PenSize: single; PenColor, FillColor: TColor; PixelSnap: boolean; FillOpacity: single = 1);
begin
  if PixelSnap and (cshEllipse in SnappedShapes) then
    Point := self.PixelSnap(Point);
  if (FillColor <> clNone) and (FillOpacity > 0) then
    FillEllipse(Point, RadiusX, RadiusY, FillColor, FillOpacity);
  if PenColor <> clNone then
    StrokeEllipse(Point, RadiusX, RadiusY, PenSize, PenColor);
end;

procedure TLfsCanvas.DrawRectangle(Rect: TLfsRect; PenSize: single; PenColor, FillColor: TColor; PixelSnap: boolean);
begin
  if PixelSnap and (cshRectangle in SnappedShapes) then
    Rect := self.PixelSnap(Rect);
  if FillColor <> clNone then
    FillRectangle(Rect, FillColor);
  if PenColor <> clNone then
    StrokeRectangle(Rect, PenSize, PenColor);
end;

// UTF-16 converted with the process code page (CP_ACP), so that a multi-byte character
// (e.g. the degree sign in UTF-8: C2 B0) is one character
function TLfsCanvas.DrawText(const Text: string; Point: TLfsPoint; Font: TFont; FillColor: TColor; Alignment: TLfsDrawTextAlignment; PixelSnap: boolean): TLfsSize;
var
  WideText: WideString;
  Origin: TLfsPoint;
begin
  WideText := LfsToWide(Text);
  Result := MeasureText(WideText, Font);
  Origin := TextOrigin(AlignPoint(Point, Result.Width, Result.Height, Alignment), PixelSnap);
  if FillColor <> clNone then
    FillRectangle(LfsRect(Origin.X, Origin.Y, Origin.X + Result.Width, Origin.Y + Result.Height), FillColor);
  RenderText(WideText, Origin, Font);
end;

function TLfsCanvas.TextOrigin(Point: TLfsPoint; PixelSnap: boolean): TLfsPoint;
begin
  Result := Point;
end;

function TLfsCanvas.BeginKept(const Area: TLfsRect): boolean;
begin
  Result := false;
end;

function TLfsCanvas.EndKept: TLfsKept;
begin
  Result := nil;
end;

function TLfsCanvas.DrawKept(Kept: TLfsKept): boolean;
begin
  Result := false;
end;

procedure TLfsCanvas.DrawLines(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor);
var
  i: Integer;
begin
  for i := 1 to Count - 1 do
    StrokeLine(Points[i - 1], Points[i], PenSize, PenColor);
end;

procedure TLfsCanvas.FillStrip(const Left, Right: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single);
var
  i: Integer;
begin
  if Count < 2 then exit;
  LfsReserve(FOutline, 2 * Count);
  for i := 0 to Count - 1 do
    begin
      FOutline[i] := Left[i];
      FOutline[2 * Count - 1 - i] := Right[i];
    end;
  FillPolygon(FOutline, 2 * Count, Color, Opacity);
end;

procedure TLfsCanvas.FillPolygon(const Points: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single);
begin
end;

procedure TLfsCanvas.FillRibbon(const Centers, Normals: array of TLfsPoint; const Halves: array of Single; Count: Integer; Color: TColor);
var
  i: Integer;
begin
  LfsReserve(FLeft, Count);
  LfsReserve(FRight, Count);
  for i := 0 to Count - 1 do
    begin
      FLeft[i] := LfsPoint(Centers[i].X + Normals[i].X * Halves[i], Centers[i].Y + Normals[i].Y * Halves[i]);
      FRight[i] := LfsPoint(Centers[i].X - Normals[i].X * Halves[i], Centers[i].Y - Normals[i].Y * Halves[i]);
    end;
  FillStrip(FLeft, FRight, Count, Color);
end;

class function TLfsCanvas.MiterNormals(const Points: array of TLfsPoint; Count: Integer; var Normals: TLfsPointArray): boolean;
const
  MiterLimit = 2;
var
  i, b, Last: Integer;
  Len, NX, NY, PrevX, PrevY, Dot: single;
begin
  Result := false;
  if Count < 2 then exit;
  LfsReserve(Normals, Count);
  // Unit normal of segment i in Normals[i + 1] (a zero length segment takes the one before)
  Last := -1;
  for i := 0 to Count - 2 do
    begin
      Len := LfsDistance(Points[i + 1], Points[i]);
      if Len > 0 then
        begin
          Normals[i + 1] := LfsPoint(-(Points[i + 1].Y - Points[i].Y) / Len, (Points[i + 1].X - Points[i].X) / Len);
          if Last < 0 then
            for b := 1 to i do
              Normals[b] := Normals[i + 1];
          Last := i;
        end
      else if Last >= 0 then
        Normals[i + 1] := Normals[Last + 1];
    end;
  if Last < 0 then exit;
  // Normals[i] becomes the direction at point i (segment i's normal is read before)
  PrevX := Normals[1].X;
  PrevY := Normals[1].Y;
  Normals[0] := Normals[1];
  for i := 1 to Count - 2 do
    begin
      NX := PrevX + Normals[i + 1].X;
      NY := PrevY + Normals[i + 1].Y;
      PrevX := Normals[i + 1].X;
      PrevY := Normals[i + 1].Y;
      Len := Hypot(NX, NY);
      if Len < 1E-3 then
        Normals[i] := LfsPoint(PrevX, PrevY) // turning back: no mitre
      else
        begin
          NX := NX / Len;
          NY := NY / Len;
          Dot := Max(NX * PrevX + NY * PrevY, 1 / MiterLimit);
          Normals[i] := LfsPoint(NX / Dot, NY / Dot);
        end;
    end;
  Normals[Count - 1] := LfsPoint(PrevX, PrevY);
  Result := true;
end;

// Catmull-Rom spline through Points[0..Count-1] as cubic Bezier curves into FCurve, with
// FCurveAt; the number of curve points
function TLfsCanvas.SmoothCurve(const Points: array of TLfsPoint; Count: Integer): Integer;
const
  MaxSteps = 8; // curve pieces per point to point span
var
  i, s, Steps: Integer;
  P0, P1, P2, P3, C1, C2: TLfsPoint;
  t, u: Single;
begin
  LfsReserve(FCurve, 1 + (Count - 1) * MaxSteps);
  LfsReserve(FCurveAt, Length(FCurve));
  FCurve[0] := Points[0];
  FCurveAt[0] := 0;
  Result := 1;
  for i := 0 to Count - 2 do
    begin
      // Span P1 - P2; the control points follow the neighbours P0 and P3
      P0 := Points[Max(i - 1, 0)];
      P1 := Points[i];
      P2 := Points[i + 1];
      P3 := Points[Min(i + 2, Count - 1)];
      LfsSplineControls(P0, P1, P2, P3, C1, C2);
      Steps := Max(1, Min(MaxSteps, Round(LfsDistance(P2, P1) / 3))); // about 3 pixels each
      for s := 1 to Steps do
        begin
          t := s / Steps;
          u := 1 - t;
          FCurve[Result] := LfsPoint(
            u * u * u * P1.X + 3 * u * u * t * C1.X + 3 * u * t * t * C2.X + t * t * t * P2.X,
            u * u * u * P1.Y + 3 * u * u * t * C1.Y + 3 * u * t * t * C2.Y + t * t * t * P2.Y);
          FCurveAt[Result] := i + t;
          Inc(Result);
        end;
    end;
end;

// The curve is made before FCurve is passed: an open array argument can be taken (its
// address) before the other arguments are worked out, and SmoothCurve reallocates FCurve
procedure TLfsCanvas.DrawPolyline(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor; Smooth: boolean);
var
  n: Integer;
begin
  if Count < 2 then exit;
  if not Smooth or (Count < 3) then
    DrawLines(Points, Count, PenSize, PenColor)
  else
    begin
      n := SmoothCurve(Points, Count);
      DrawLines(FCurve, n, PenSize, PenColor);
    end;
end;

procedure TLfsCanvas.DrawRoad(const Points: array of TLfsPoint; const Widths: array of Single; Count: Integer; Color: TColor);
var
  i, k, n: Integer;
  t: Single;
begin
  if Count < 2 then exit;
  n := SmoothCurve(Points, Count);
  if not MiterNormals(FCurve, n, FNormals) then exit;
  LfsReserve(FHalfWidths, n);
  for i := 0 to n - 1 do
    begin
      k := Min(Trunc(FCurveAt[i]), Count - 2);
      t := FCurveAt[i] - k;
      FHalfWidths[i] := (Widths[k] * (1 - t) + Widths[k + 1] * t) / 2;
    end;
  FillRibbon(FCurve, FNormals, FHalfWidths, n, Color);
end;

function TLfsCanvas.AlignPoint(Point: TLfsPoint; Width,
  Height: Single; Alignment: TLfsDrawTextAlignment): TLfsPoint;
begin
  result := Point;
  // Horizontal
  case Alignment of
    dtaRightTop, dtaRightMiddle, dtaRightBottom:
      result.X := result.X - Width;
    dtaTopCenter, dtaBottomCenter, dtaCenter:
      result.X := result.X - Width / 2;
  end;
  // Vertical
  case Alignment of
    dtaLeftMiddle, dtaRightMiddle, dtaCenter:
      result.Y := result.Y - Height / 2;
    dtaLeftBottom, dtaRightBottom, dtaBottomCenter:
      result.Y := result.Y - Height;
  end;
end;

function TLfsCanvas.PixelSnap(N: Single): Single;
begin
  result := Round(N) + 0.5
end;

function TLfsCanvas.PixelSnap(X, Y: Single): TLfsPoint;
begin
  result := LfsPoint(PixelSnap(X), PixelSnap(Y));
end;

function TLfsCanvas.PixelSnap(Point: TLfsPoint): TLfsPoint;
begin
  result := PixelSnap(Point.X, Point.Y);
end;

function TLfsCanvas.PixelSnap(Rect: TLfsRect): TLfsRect;
begin
  result := LfsRect(PixelSnap(Rect.left), PixelSnap(Rect.top), PixelSnap(Rect.right), PixelSnap(Rect.bottom));
end;

end.
