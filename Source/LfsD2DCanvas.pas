unit LfsD2DCanvas;

{$INCLUDE .\LfsDefines.inc}

// Direct2D through LfsD2D on every Delphi version. TLfsPoint, TLfsRect and TLfsColorF have
// the layouts of D2D1_POINT_2F, D2D1_RECT_F and D2D1_COLOR_F: they are typecast.

interface

uses
  Windows, Controls, Graphics, Classes, Contnrs, Types, Sysutils,
  LfsD2D, LfsGdiP, LfsTypes, LfsCanvas;

type
  // Holds a text format interface in the (object based) font cache
  TLfsD2DTextFormat = class(TObject)
  public
    TextFormat: IDWriteTextFormat;
    constructor Create(TextFormat: IDWriteTextFormat);
  end;

  TLfsD2DCanvas = class(TLfsCanvas)
  private
    FFactory: ID2D1Factory;
    FDWriteFactory: IDWriteFactory;
    FRenderTarget: ID2D1HwndRenderTarget;
    FBrush: ID2D1SolidColorBrush;
    FTextLayout: IDWriteTextLayout; // MeasureText: the text laid out
    FRoundJoins: IUnknown; // the stroke style of DrawLines
    FLost: boolean;
    FPictures: TObjectList; // of TPicture: those of the last paint, as bitmaps of the render target
    procedure SetBrushColor(Color: TColor; Opacity: single = 1);
    function CreateTextFormat(Font: TFont): TObject;
    function Path(const Points: array of TLfsPoint; Count: Integer; Filled: boolean): ID2D1PathGeometry;
  protected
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
    procedure DrawPicture(Picture: TLfsGPPicture; const Rect: TLfsRect); override;
    // clNone: nothing at all, for a target with an alpha
    procedure Clear(Color: TColor); override;
    // There is no render target, or the last paint lost it (another display, a driver begun anew): make a new canvas
    property Lost: boolean read FLost;
  end;

implementation

const
  NoLocale: array[0..0] of WideChar = (#0); // the user's locale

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

constructor TLfsD2DCanvas.Create(Control: TCustomControl);
var
  Factory: IUnknown;
  Target: TD2D1HwndRenderTargetProperties;
  Stroke: TD2D1StrokeStyleProperties;
begin
  inherited;
  FPictures := TObjectList.Create;
  D2D1CreateFactory(D2D1_FACTORY_TYPE_SINGLE_THREADED, IID_ID2D1Factory, nil, FFactory);
  // A frame is shown at once: waiting for the display's refresh would hold the UI thread up
  // to a refresh period at every paint
  Target := D2D1HwndRenderTargetProperties(Control.Handle, D2D1SizeU(Control.Width, Control.Height));
  Target.presentOptions := D2D1_PRESENT_OPTIONS_IMMEDIATELY;
  FLost := Failed(FFactory.CreateHwndRenderTarget(TargetProperties, Target, FRenderTarget));
  if FLost then exit;
  FillChar(Stroke, SizeOf(Stroke), 0);
  Stroke.lineJoin := D2D1_LINE_JOIN_ROUND;
  Stroke.miterLimit := 1;
  FFactory.CreateStrokeStyle(Stroke, nil, 0, FRoundJoins);
  DWriteCreateFactory(DWRITE_FACTORY_TYPE_SHARED, IID_IDWriteFactory, Factory);
  FDWriteFactory := Factory as IDWriteFactory;
  FRenderTarget.CreateSolidColorBrush(TD2D1ColorF(LfsColorF(clBlack)), nil, FBrush);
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
  FontCache.Clear; // releases the text formats before their factory
  FTextLayout := nil;
  FRoundJoins := nil;
  FBrush := nil;
  FRenderTarget := nil;
  FFactory := nil;
  FDWriteFactory := nil;
  inherited;
end;

procedure TLfsD2DCanvas.BeginPaint(Canvas: TCanvas);
begin
  FRenderTarget.BeginDraw;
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
  SizeU := D2D1SizeU(Control.Width, Control.Height);
  FRenderTarget.Resize(SizeU);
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
  FDWriteFactory.CreateTextLayout(PWideChar(Text), Length(Text),
    TLfsD2DTextFormat(FontCache.Get(Font, CreateTextFormat)).TextFormat,
    Control.Width, Control.Height, FTextLayout);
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

// The line through Points, or the area in it; nil for one that cannot be made
function TLfsD2DCanvas.Path(const Points: array of TLfsPoint; Count: Integer; Filled: boolean): ID2D1PathGeometry;
const
  Begins: array[boolean] of D2D1_ENUM = (D2D1_FIGURE_BEGIN_HOLLOW, D2D1_FIGURE_BEGIN_FILLED);
  Ends: array[boolean] of D2D1_ENUM = (D2D1_FIGURE_END_OPEN, D2D1_FIGURE_END_CLOSED);
var
  Sink: ID2D1GeometrySink;
begin
  Result := nil;
  if Failed(FFactory.CreatePathGeometry(Result)) then exit;
  if Succeeded(Result.Open(Sink)) then
    begin
      Sink.SetFillMode(D2D1_FILL_MODE_WINDING);
      Sink.BeginFigure(TD2DPoint2f(Points[0]), Begins[Filled]);
      Sink.AddLines(PD2D1Point2F(@Points[1]), Count - 1);
      Sink.EndFigure(Ends[Filled]);
      if Succeeded(Sink.Close) then exit;
    end;
  Result := nil;
end;

procedure TLfsD2DCanvas.FillPolygon(const Points: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single);
var
  Area: ID2D1PathGeometry;
begin
  if Count < 3 then exit;
  Area := Path(Points, Count, true);
  if Area = nil then exit;
  SetBrushColor(Color, Opacity);
  FRenderTarget.FillGeometry(Area, FBrush, nil);
end;

procedure TLfsD2DCanvas.DrawLines(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor);
var
  Line: ID2D1PathGeometry;
begin
  if Count < 2 then exit;
  Line := Path(Points, Count, false);
  if Line = nil then exit;
  SetBrushColor(PenColor);
  FRenderTarget.DrawGeometry(Line, FBrush, PenSize, FRoundJoins);
end;

// Its pixels go to the render target once, as long as each paint has it
procedure TLfsD2DCanvas.DrawPicture(Picture: TLfsGPPicture; const Rect: TLfsRect);
const
  Properties: TD2D1BitmapProperties = (
    pixelFormat: (format: DXGI_FORMAT_B8G8R8A8_UNORM; alphaMode: D2D1_ALPHA_MODE_PREMULTIPLIED); dpiX: 96; dpiY: 96);
var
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
  FRenderTarget.DrawBitmap(Kept.Bitmap, TD2D1RectF(Rect), Opacity, D2D1_BITMAP_INTERPOLATION_MODE_LINEAR, nil);
end;

function TLfsD2DCanvas.CreateTextFormat(Font: TFont): TObject;
var
  TextFormat: IDWriteTextFormat;
  FontStyle, FontWeight: D2D1_ENUM;
begin
  FontStyle := DWRITE_FONT_STYLE_NORMAL;
  FontWeight := DWRITE_FONT_WEIGHT_NORMAL;
  if fsBold in Font.Style then
    FontWeight := DWRITE_FONT_WEIGHT_BOLD;
  if fsItalic in Font.Style then
    FontStyle := DWRITE_FONT_STYLE_ITALIC;
  FDWriteFactory.CreateTextFormat(
    PWideChar(WideString(Font.Name)),
    nil,
    FontWeight,
    FontStyle,
    DWRITE_FONT_STRETCH_NORMAL,
    Font.Size * (96 / 72), // points to device independent pixels
    @NoLocale,
    TextFormat);
  Result := TLfsD2DTextFormat.Create(TextFormat);
end;

end.
