{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsD2DCanvas;

{$INCLUDE .\LfsDefines.inc}

// Direct2D through LfsD2D on every Delphi version. TLfsPoint, TLfsRect and TLfsColorF have
// the layouts of D2D1_POINT_2F, D2D1_RECT_F and D2D1_COLOR_F: they are typecast.

interface

uses
  Windows, Controls, Graphics, Classes, Contnrs, Types, Sysutils, Math,
  LfsD2D, LfsGdiP, LfsTypes, LfsPath, LfsCanvas;

type
  // Holds a text format interface in the (object based) font cache
  TLfsD2DTextFormat = class(TObject)
  public
    TextFormat: IDWriteTextFormat;
    constructor Create(TextFormat: IDWriteTextFormat);
  end;

  // What a shape is filled or drawn with: a colour, or a gradient of several, in the coordinates of the shape
  TLfsPaintKind = (pkColor, pkLinear, pkRadial);
  TLfsPaint = record
    Kind: TLfsPaintKind;
    Colors: array of TLfsColorF; // pkColor: one
    Stops: TLfsSingleArray; // where each is, 0 to 1
    From, Upto: TLfsPoint; // pkLinear: from the first colour to the last; pkRadial: From is the middle
    Radius: Single; // pkRadial: of the last colour
  end;

  // Kept as a bitmap of the render target
  TLfsD2DKept = class(TLfsKept)
  private
    FBitmap: IUnknown;
    FArea: TLfsRect; // of the canvas, whole pixels
    FCanvas: Integer; // TLfsD2DCanvas.FNumber: no other one can draw it
  end;

  TLfsLineEnds = (leFlat, leRound, leSquare);

  // A text laid out in one font, each run in its own colour (LfsTextRuns; -1: that of the paint)
  TLfsD2DText = class
  private
    FLayout: IDWriteTextLayout;
    FRuns: TLfsTextRuns;
    FSize: TLfsSize;
  public
    // Size: of the font, in the units it is drawn in
    constructor Create(const Runs: TLfsTextRuns; const FontName: string; Size: Single; Bold, Italic: boolean);
    property Size: TLfsSize read FSize;
  end;

  TLfsD2DCanvas = class(TLfsCanvas)
  private
    FRenderTarget: ID2D1RenderTarget;
    FBrush: ID2D1SolidColorBrush;
    FTextLayout: IDWriteTextLayout; // MeasureText: the text laid out
    FRoundJoins: IUnknown; // the stroke style of DrawLines
    FPath: TLfsPath; // of DrawLines and FillPolygon
    FLost: boolean;
    FPictures: TObjectList; // of TPicture: those of the last paint, as bitmaps of the render target
    FLayers: array of IUnknown; // one for each PushLayer inside another
    FLayer: Integer; // how many are open
    FNumber: Integer; // another one for each canvas
    FOuter: ID2D1RenderTarget; // its own while FRenderTarget is that of BeginKept
    FKept: TLfsD2DKept; // that one's
    procedure SetBrushColor(Color: TColor; Opacity: single = 1);
    function CreateTextFormat(Font: TFont): TObject;
    function Lines(const Points: array of TLfsPoint; Count: Integer; Closed: boolean): ID2D1Geometry;
    function Brush(const Paint: TLfsPaint): ID2D1Brush;
    procedure SetTransform(const Value: TLfsTransform);
  protected
    // Its render target; a failure's code when there is none
    function NewTarget(out Target: ID2D1RenderTarget): HResult; virtual;
    // Its kind of render target: the default one
    class function TargetProperties: TD2D1RenderTargetProperties; virtual;
    class function SnappedShapes: TLfsCanvasShapes; override;
    procedure StrokeLine(StartPoint, EndPoint: TLfsPoint; PenSize: single; PenColor: TColor); override;
    procedure FillEllipse(Point: TLfsPoint; RadiusX, RadiusY: single; Color: TColor; Opacity: single); override;
    procedure StrokeEllipse(Point: TLfsPoint; RadiusX, RadiusY, PenSize: single; PenColor: TColor); override;
    procedure DrawLines(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor); override;
    procedure FillRectangle(Rect: TLfsRect; Color: TColor); override;
    procedure StrokeRectangle(Rect: TLfsRect; PenSize: single; PenColor: TColor); override;
    function MeasureText(const Text: WideString; Font: TFont): TLfsSize; override;
    procedure RenderText(const Text: WideString; Origin: TLfsPoint; Font: TFont); override;
  public
    constructor Create(Control: TCustomControl); override;
    class function DrawsOnWindow: boolean; override;
    destructor Destroy; override;
    procedure BeginPaint(Canvas: TCanvas); override;
    procedure EndPaint(Canvas: TCanvas); override;
    procedure Resize; override;
    procedure FillPolygon(const Points: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single = 1); override;
    // clNone: nothing at all, for a target with an alpha
    procedure Clear(Color: TColor); override;
    // What follows is in coordinates of its own; a paint begins with LfsNoTransform
    property Transform: TLfsTransform write SetTransform;
    // Until PopLayer all goes into a layer of its own, seen inside Mask alone (nil: everywhere) and as much as Opacity
    // (0..1) says; Mask is in the coordinates of now
    procedure PushLayer(const Mask: ID2D1Geometry; Opacity: Single);
    procedure PopLayer;
    // Shape: LfsD2DGeometry's; Style: LfsD2DStroke's
    procedure FillShape(const Shape: ID2D1Geometry; const Paint: TLfsPaint);
    procedure StrokeShape(const Shape: ID2D1Geometry; const Paint: TLfsPaint; Thickness: Single; const Style: IUnknown);
    // Its top left at Origin, with an outline so thick around it (0: none)
    procedure DrawLaidOut(Text: TLfsD2DText; const Origin: TLfsPoint; const Paint: TLfsPaint; OutlineSize: Single;
      const Outline: TLfsPaint);
    // The part of the picture (its pixels; without a width: all of it) in Rect
    procedure DrawPicture(Picture: TLfsGPPicture; const Rect, Part: TLfsRect);
    function BeginKept(const Area: TLfsRect): boolean; override;
    function EndKept: TLfsKept; override;
    // As much of it as Opacity says
    function DrawKept(Kept: TLfsKept): boolean; override;
    // There is no render target, or the last paint lost it (another display, a driver begun anew): make a new canvas
    property Lost: boolean read FLost;
  end;

  // Draws over what is on a bitmap already
  TLfsD2DBitmapCanvas = class(TLfsD2DCanvas)
  private
    FBitmap: Graphics.TBitmap;
  protected
    function NewTarget(out Target: ID2D1RenderTarget): HResult; override;
    class function TargetProperties: TD2D1RenderTargetProperties; override;
  public
    constructor CreateFor(Bitmap: Graphics.TBitmap);
  end;

// A path as Direct2D has it, for any canvas; EvenOdd: a part inside another is a hole, whichever way it goes round.
// nil for one that cannot be made
function LfsD2DGeometry(Path: TLfsPath; EvenOdd: boolean = false): ID2D1Geometry;
// How a line Thickness thick is drawn: Dash has the lengths of its pieces and of the gaps between them, in turn (none:
// one piece); Sharp: its corners are pointed, not round
function LfsD2DStroke(Thickness: Single; const Dash: array of Single; Ends: TLfsLineEnds; Sharp: boolean): IUnknown;

implementation

const
  NoLocale: array[0..0] of WideChar = (#0); // the user's locale
  Endless = 100000; // the space a text is laid out in: it stays on one line

type
  TPicture = class
    Number: Integer; // TLfsGPPicture's
    Bitmap: IUnknown;
    Used: boolean; // in the paint that runs
  end;

{ TLfsD2DTextFormat }

constructor TLfsD2DTextFormat.Create(TextFormat: IDWriteTextFormat);
begin
  inherited Create;
  self.TextFormat := TextFormat;
end;

{ TLfsD2DCanvas }

var
  LastCanvas: Integer = 0;

constructor TLfsD2DCanvas.Create(Control: TCustomControl);
begin
  inherited;
  Inc(LastCanvas);
  FNumber := LastCanvas;
  FPictures := TObjectList.Create;
  FPath := TLfsPath.Create;
  FLost := Failed(NewTarget(FRenderTarget));
  if FLost then exit;
  FRoundJoins := LfsD2DStroke(1, [], leFlat, false);
  FRenderTarget.CreateSolidColorBrush(TD2D1ColorF(LfsColorF(clBlack)), nil, FBrush);
end;

function TLfsD2DCanvas.NewTarget(out Target: ID2D1RenderTarget): HResult;
var
  Properties: TD2D1HwndRenderTargetProperties;
  Window: ID2D1HwndRenderTarget;
begin
  // A frame is shown at once: waiting for the display's refresh would hold the UI thread up
  // to a refresh period at every paint
  Properties := D2D1HwndRenderTargetProperties(Control.Handle, D2D1SizeU(Control.ClientWidth, Control.ClientHeight));
  Properties.presentOptions := D2D1_PRESENT_OPTIONS_IMMEDIATELY;
  Result := LfsD2DFactory.CreateHwndRenderTarget(TargetProperties, Properties, Window);
  Target := Window;
end;

class function TLfsD2DCanvas.TargetProperties: TD2D1RenderTargetProperties;
begin
  Result := D2D1RenderTargetProperties;
end;

class function TLfsD2DCanvas.DrawsOnWindow: boolean;
begin
  Result := true;
end;

class function TLfsD2DCanvas.SnappedShapes: TLfsCanvasShapes;
begin
  Result := [cshLine, cshRectangle];
end;

destructor TLfsD2DCanvas.Destroy;
begin
  FreeAndNil(FPictures);
  FPath.Free;
  inherited;
end;

procedure TLfsD2DCanvas.BeginPaint(Canvas: TCanvas);
begin
  FRenderTarget.BeginDraw;
  Transform := LfsNoTransform;
end;

procedure TLfsD2DCanvas.EndPaint(Canvas: TCanvas);
var
  i: Integer;
begin
  FLost := Failed(FRenderTarget.EndDraw(nil, nil));
  for i := FPictures.Count - 1 downto 0 do
    if TPicture(FPictures[i]).Used then TPicture(FPictures[i]).Used := false else FPictures.Delete(i);
end;

procedure TLfsD2DCanvas.Resize;
var
  SizeU: TD2DSizeU;
begin
  SizeU := D2D1SizeU(Control.ClientWidth, Control.ClientHeight);
  (FRenderTarget as ID2D1HwndRenderTarget).Resize(SizeU);
end;

procedure TLfsD2DCanvas.SetBrushColor(Color: TColor; Opacity: single = 1);
begin
  FBrush.SetColor(TD2D1ColorF(LfsColorF(Color, Opacity * Self.Opacity)));
end;

procedure TLfsD2DCanvas.StrokeLine(StartPoint, EndPoint: TLfsPoint; PenSize: single; PenColor: TColor);
begin
  SetBrushColor(PenColor);
  FRenderTarget.DrawLine(TD2DPoint2f(StartPoint), TD2DPoint2f(EndPoint), FBrush, PenSize, nil);
end;

procedure TLfsD2DCanvas.FillEllipse(Point: TLfsPoint; RadiusX, RadiusY: single; Color: TColor; Opacity: single);
begin
  SetBrushColor(Color, Opacity);
  FRenderTarget.FillEllipse(D2D1Ellipse(TD2DPoint2f(Point), RadiusX, RadiusY), FBrush);
end;

procedure TLfsD2DCanvas.StrokeEllipse(Point: TLfsPoint; RadiusX, RadiusY, PenSize: single; PenColor: TColor);
begin
  SetBrushColor(PenColor);
  FRenderTarget.DrawEllipse(D2D1Ellipse(TD2DPoint2f(Point), RadiusX, RadiusY), FBrush, PenSize, nil);
end;

procedure TLfsD2DCanvas.FillRectangle(Rect: TLfsRect; Color: TColor);
begin
  SetBrushColor(Color);
  FRenderTarget.FillRectangle(TD2D1RectF(Rect), FBrush);
end;

procedure TLfsD2DCanvas.StrokeRectangle(Rect: TLfsRect; PenSize: single; PenColor: TColor);
begin
  SetBrushColor(PenColor);
  FRenderTarget.DrawRectangle(TD2D1RectF(Rect), FBrush, PenSize, nil);
end;

function TLfsD2DCanvas.MeasureText(const Text: WideString; Font: TFont): TLfsSize;
var
  TextMetrics: TDwriteTextMetrics;
begin
  LfsDWriteFactory.CreateTextLayout(PWideChar(Text), Length(Text),
    TLfsD2DTextFormat(FontCache.Get(Font, CreateTextFormat)).TextFormat, Endless, Endless, FTextLayout);
  FTextLayout.GetMetrics(TextMetrics);
  Result := LfsSize(TextMetrics.width, TextMetrics.height);
end;

procedure TLfsD2DCanvas.RenderText(const Text: WideString; Origin: TLfsPoint; Font: TFont);
begin
  SetBrushColor(Font.Color);
  FRenderTarget.DrawTextLayout(TD2DPoint2f(Origin), FTextLayout, FBrush, D2D1_DRAW_TEXT_OPTIONS_NO_SNAP);
end;

procedure TLfsD2DCanvas.Clear(Color: TColor);
begin
  if Color = clNone then
    FRenderTarget.Clear(D2D1ColorF(0, 0, 0, 0))
  else
    FRenderTarget.Clear(TD2D1ColorF(LfsColorF(Color)));
end;

procedure TLfsD2DCanvas.SetTransform(const Value: TLfsTransform);
begin
  if Assigned(FKept) then
    FRenderTarget.SetTransform(TD2D1Matrix3x2F(LfsTransforms(Value, LfsTransform(-FKept.FArea.Left, -FKept.FArea.Top))))
  else
    FRenderTarget.SetTransform(TD2D1Matrix3x2F(Value));
end;

function TLfsD2DCanvas.BeginKept(const Area: TLfsRect): boolean;
var
  Size: TLfsSize;
  Target: IUnknown;
begin
  Result := false;
  FKept := TLfsD2DKept.Create;
  FKept.FArea := LfsRect(Floor(Area.Left) - 1, Floor(Area.Top) - 1, Ceil(Area.Right) + 1, Ceil(Area.Bottom) + 1);
  FKept.FCanvas := FNumber;
  Size := LfsSize(FKept.FArea.Right - FKept.FArea.Left, FKept.FArea.Bottom - FKept.FArea.Top);
  if Failed(FRenderTarget.CreateCompatibleRenderTarget(@Size, nil, nil, 0, Target)) then
    begin
      FreeAndNil(FKept);
      exit;
    end;
  FOuter := FRenderTarget;
  FRenderTarget := Target as ID2D1RenderTarget;
  FRenderTarget.BeginDraw;
  FRenderTarget.Clear(D2D1ColorF(0, 0, 0, 0));
  // By the Area's corner, also for what is drawn without a transform of its own
  Transform := LfsNoTransform;
  Result := true;
end;

function TLfsD2DCanvas.EndKept: TLfsKept;
begin
  Result := FKept;
  FKept := nil;
  if Failed(FRenderTarget.EndDraw(nil, nil)) or
    Failed((FRenderTarget as ID2D1BitmapRenderTarget).GetBitmap(TLfsD2DKept(Result).FBitmap)) then FreeAndNil(Result);
  FRenderTarget := FOuter;
  FOuter := nil;
end;

function TLfsD2DCanvas.DrawKept(Kept: TLfsKept): boolean;
var
  Mine: TLfsD2DKept absolute Kept;
begin
  Result := (Kept is TLfsD2DKept) and (Mine.FCanvas = FNumber);
  if not Result then exit;
  Transform := LfsNoTransform;
  FRenderTarget.DrawBitmap(Mine.FBitmap, TD2D1RectF(Mine.FArea), Opacity, D2D1_BITMAP_INTERPOLATION_MODE_LINEAR, nil);
end;

procedure TLfsD2DCanvas.PushLayer(const Mask: ID2D1Geometry; Opacity: Single);
const
  Far = 1E6;
var
  Layer: TD2D1LayerParameters;
begin
  if FLayer = Length(FLayers) then
    begin
      SetLength(FLayers, FLayer + 1);
      FRenderTarget.CreateLayer(nil, FLayers[FLayer]);
    end;
  FillChar(Layer, SizeOf(Layer), 0);
  Layer.contentBounds := TD2D1RectF(LfsRect(-Far, -Far, Far, Far));
  Layer.geometricMask := Pointer(Mask);
  Layer.maskTransform := TD2D1Matrix3x2F(LfsNoTransform);
  Layer.opacity := Opacity;
  FRenderTarget.PushLayer(Layer, FLayers[FLayer]);
  Inc(FLayer);
end;

procedure TLfsD2DCanvas.PopLayer;
begin
  FRenderTarget.PopLayer;
  Dec(FLayer);
end;

// Valid until the next brush: a colour is always the same one
function TLfsD2DCanvas.Brush(const Paint: TLfsPaint): ID2D1Brush;
var
  Stops: array of TD2D1GradientStop;
  Collection: IUnknown;
  Linear: TD2D1LinearGradientBrushProperties;
  Radial: TD2D1RadialGradientBrushProperties;
  Color: TLfsColorF;
  i: Integer;
begin
  Color := Paint.Colors[0];
  Color.A := Color.A * Opacity;
  FBrush.SetColor(TD2D1ColorF(Color));
  Result := FBrush;
  if Paint.Kind = pkColor then exit;
  SetLength(Stops, Length(Paint.Colors));
  for i := 0 to High(Stops) do
    begin
      Stops[i].position := Paint.Stops[i];
      Stops[i].color := TD2D1ColorF(Paint.Colors[i]);
      Stops[i].color.a := Stops[i].color.a * Opacity;
    end;
  if Failed(FRenderTarget.CreateGradientStopCollection(@Stops[0], Length(Stops), D2D1_GAMMA_2_2,
    D2D1_EXTEND_MODE_CLAMP, Collection)) then exit;
  if Paint.Kind = pkLinear then
    begin
      Linear.startPoint := TD2DPoint2f(Paint.From);
      Linear.endPoint := TD2DPoint2f(Paint.Upto);
      FRenderTarget.CreateLinearGradientBrush(Linear, nil, Collection, Result);
    end
  else
    begin
      FillChar(Radial, SizeOf(Radial), 0);
      Radial.center := TD2DPoint2f(Paint.From);
      Radial.radiusX := Paint.Radius;
      Radial.radiusY := Paint.Radius;
      FRenderTarget.CreateRadialGradientBrush(Radial, nil, Collection, Result);
    end;
  if Result = nil then Result := FBrush;
end;

procedure TLfsD2DCanvas.FillShape(const Shape: ID2D1Geometry; const Paint: TLfsPaint);
begin
  if Assigned(Shape) then FRenderTarget.FillGeometry(Shape, Brush(Paint), nil);
end;

procedure TLfsD2DCanvas.StrokeShape(const Shape: ID2D1Geometry; const Paint: TLfsPaint; Thickness: Single;
  const Style: IUnknown);
begin
  if Assigned(Shape) then FRenderTarget.DrawGeometry(Shape, Brush(Paint), Thickness, Style);
end;

procedure TLfsD2DCanvas.DrawLaidOut(Text: TLfsD2DText; const Origin: TLfsPoint; const Paint: TLfsPaint;
  OutlineSize: Single; const Outline: TLfsPaint);
const
  Around = 16; // an outline is the text this many times, on a circle
var
  Range: TDWriteTextRange;
  Own: ID2D1SolidColorBrush;
  Color: TLfsColorF;
  S, C: Extended;
  i: Integer;
begin
  if Text.FLayout = nil then exit;
  Range.startPosition := 0;
  Range.length := Cardinal(-1);
  Text.FLayout.SetDrawingEffect(nil, Range);
  if OutlineSize > 0 then
    for i := 0 to Around - 1 do
      begin
        SinCos(2 * Pi * i / Around, S, C);
        FRenderTarget.DrawTextLayout(D2D1PointF(Origin.X + OutlineSize * C, Origin.Y + OutlineSize * S), Text.FLayout,
          Brush(Outline), D2D1_DRAW_TEXT_OPTIONS_NO_SNAP);
      end;
  for i := 0 to High(Text.FRuns) do
    begin
      Range.length := Length(Text.FRuns[i].Text);
      if Text.FRuns[i].Color >= 0 then
        begin
          Color := LfsColorF(LfsTextColors[Text.FRuns[i].Color], Opacity);
          Own := nil;
          FRenderTarget.CreateSolidColorBrush(TD2D1ColorF(Color), nil, Own);
          Text.FLayout.SetDrawingEffect(Own, Range);
        end;
      Inc(Range.startPosition, Range.length);
    end;
  FRenderTarget.DrawTextLayout(TD2DPoint2f(Origin), Text.FLayout, Brush(Paint), D2D1_DRAW_TEXT_OPTIONS_NO_SNAP);
end;

function TLfsD2DCanvas.Lines(const Points: array of TLfsPoint; Count: Integer; Closed: boolean): ID2D1Geometry;
begin
  FPath.Clear;
  FPath.AddLines(Points, Count, false, Closed);
  Result := LfsD2DGeometry(FPath);
end;

procedure TLfsD2DCanvas.FillPolygon(const Points: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single);
var
  Area: ID2D1Geometry;
begin
  if Count < 3 then exit;
  Area := Lines(Points, Count, true);
  if Area = nil then exit;
  SetBrushColor(Color, Opacity);
  FRenderTarget.FillGeometry(Area, FBrush, nil);
end;

procedure TLfsD2DCanvas.DrawLines(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor);
var
  Line: ID2D1Geometry;
begin
  if Count < 2 then exit;
  Line := Lines(Points, Count, false);
  if Line = nil then exit;
  SetBrushColor(PenColor);
  FRenderTarget.DrawGeometry(Line, FBrush, PenSize, FRoundJoins);
end;

// Its pixels go to the render target once, as long as each paint has it
procedure TLfsD2DCanvas.DrawPicture(Picture: TLfsGPPicture; const Rect, Part: TLfsRect);
const
  Properties: TD2D1BitmapProperties = (
    pixelFormat: (format: DXGI_FORMAT_B8G8R8A8_UNORM; alphaMode: D2D1_ALPHA_MODE_PREMULTIPLIED); dpiX: 96; dpiY: 96);
var
  Source: Pointer;
  Kept: TPicture;
  Bitmap: IUnknown;
  i: Integer;
begin
  Kept := nil;
  for i := 0 to FPictures.Count - 1 do
    if TPicture(FPictures[i]).Number = Picture.Number then Kept := TPicture(FPictures[i]);
  if Kept = nil then
    begin
      if Failed(FRenderTarget.CreateBitmap(D2D1SizeU(Picture.Width, Picture.Height), Picture.Pixels, Picture.Width * 4,
        Properties, Bitmap)) then exit;
      Kept := TPicture.Create;
      Kept.Number := Picture.Number;
      Kept.Bitmap := Bitmap;
      FPictures.Add(Kept);
    end;
  Kept.Used := true;
  if Part.Right > Part.Left then Source := @Part else Source := nil;
  FRenderTarget.DrawBitmap(Kept.Bitmap, TD2D1RectF(Rect), Opacity, D2D1_BITMAP_INTERPOLATION_MODE_LINEAR, Source);
end;

// Size in the units drawn in
function LaidOutFormat(const FontName: string; Size: Single; Bold, Italic: boolean): IDWriteTextFormat;
const
  Weights: array[boolean] of D2D1_ENUM = (DWRITE_FONT_WEIGHT_NORMAL, DWRITE_FONT_WEIGHT_BOLD);
  Styles: array[boolean] of D2D1_ENUM = (DWRITE_FONT_STYLE_NORMAL, DWRITE_FONT_STYLE_ITALIC);
begin
  LfsDWriteFactory.CreateTextFormat(PWideChar(LfsToWide(FontName)), nil, Weights[Bold], Styles[Italic],
    DWRITE_FONT_STRETCH_NORMAL, Size, @NoLocale, Result);
end;

function TLfsD2DCanvas.CreateTextFormat(Font: TFont): TObject;
begin
  Result := TLfsD2DTextFormat.Create(LaidOutFormat(Font.Name, Font.Size * (96 / 72), // points to device independent pixels
    fsBold in Font.Style, fsItalic in Font.Style));
end;

{ TLfsD2DText }

constructor TLfsD2DText.Create(const Runs: TLfsTextRuns; const FontName: string; Size: Single; Bold, Italic: boolean);
var
  Text: WideString;
  Metrics: TDwriteTextMetrics;
  i: Integer;
begin
  inherited Create;
  FRuns := Runs;
  Text := '';
  for i := 0 to High(Runs) do
    Text := Text + Runs[i].Text;
  if Failed(LfsDWriteFactory.CreateTextLayout(PWideChar(Text), Length(Text), LaidOutFormat(FontName, Size, Bold, Italic),
    Endless, Endless, FLayout)) then exit;
  FLayout.GetMetrics(Metrics);
  FSize := LfsSize(Metrics.width, Metrics.height);
end;

{ TLfsD2DBitmapCanvas }

constructor TLfsD2DBitmapCanvas.CreateFor(Bitmap: Graphics.TBitmap);
begin
  FBitmap := Bitmap;
  Create(nil);
end;

function TLfsD2DBitmapCanvas.NewTarget(out Target: ID2D1RenderTarget): HResult;
var
  Context: ID2D1DCRenderTarget;
begin
  Result := LfsD2DFactory.CreateDCRenderTarget(TargetProperties, Context);
  if Succeeded(Result) then
    Result := Context.BindDC(FBitmap.Canvas.Handle, Rect(0, 0, FBitmap.Width, FBitmap.Height));
  Target := Context;
end;

// Pixels for units whatever Windows' scale is
class function TLfsD2DBitmapCanvas.TargetProperties: TD2D1RenderTargetProperties;
begin
  Result := LfsD2DPixelTarget;
end;

{ Shapes }

function LfsD2DGeometry(Path: TLfsPath; EvenOdd: boolean): ID2D1Geometry;
const
  Modes: array[boolean] of D2D1_ENUM = (D2D1_FILL_MODE_WINDING, D2D1_FILL_MODE_ALTERNATE);
var
  Shape: ID2D1PathGeometry;
  Sink: ID2D1GeometrySink;
  i, At: Integer;
  Open: boolean;

  // An outline left open is filled all the same
  procedure Finish(How: D2D1_ENUM);
  begin
    if Open then Sink.EndFigure(How);
    Open := false;
  end;

begin
  Result := nil;
  if Failed(LfsD2DFactory.CreatePathGeometry(Shape)) or Failed(Shape.Open(Sink)) then exit;
  Sink.SetFillMode(Modes[EvenOdd]);
  At := 0; // the run's first point
  Open := false;
  for i := 0 to Path.RunCount - 1 do
    with Path.Runs[i] do
      case Step of
        psMove:
          begin
            Finish(D2D1_FIGURE_END_OPEN);
            Sink.BeginFigure(TD2DPoint2f(Path.Points[At]), D2D1_FIGURE_BEGIN_FILLED);
            Open := true;
            Inc(At);
          end;
        psLine:
          begin
            Sink.AddLines(PD2D1Point2F(@Path.Points[At]), Count);
            Inc(At, Count);
          end;
        psCurve:
          begin
            Sink.AddBeziers(PD2D1Point2F(@Path.Points[At]), Count);
            Inc(At, 3 * Count);
          end;
        psClose: Finish(D2D1_FIGURE_END_CLOSED);
      end;
  Finish(D2D1_FIGURE_END_OPEN);
  if Succeeded(Sink.Close) then Result := Shape;
end;

function LfsD2DStroke(Thickness: Single; const Dash: array of Single; Ends: TLfsLineEnds; Sharp: boolean): IUnknown;
const
  Caps: array[TLfsLineEnds] of D2D1_ENUM = (D2D1_CAP_STYLE_FLAT, D2D1_CAP_STYLE_ROUND, D2D1_CAP_STYLE_SQUARE);
  Joins: array[boolean] of D2D1_ENUM = (D2D1_LINE_JOIN_ROUND, D2D1_LINE_JOIN_MITER);
var
  Stroke: TD2D1StrokeStyleProperties;
  Lengths: TLfsSingleArray; // Direct2D's are shares of the thickness
  Dashes: Pointer;
  i: Integer;
begin
  Stroke.startCap := Caps[Ends];
  Stroke.endCap := Caps[Ends];
  Stroke.dashCap := Caps[Ends];
  Stroke.lineJoin := Joins[Sharp];
  Stroke.miterLimit := 10;
  Stroke.dashStyle := D2D1_DASH_STYLE_SOLID;
  Stroke.dashOffset := 0;
  Dashes := nil;
  SetLength(Lengths, Length(Dash));
  for i := 0 to High(Dash) do
    Lengths[i] := Dash[i] / Thickness;
  if Length(Dash) > 0 then
    begin
      Stroke.dashStyle := D2D1_DASH_STYLE_CUSTOM;
      Dashes := @Lengths[0];
    end;
  LfsD2DFactory.CreateStrokeStyle(Stroke, Dashes, Length(Dash), Result);
end;

end.
