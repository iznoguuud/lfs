{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsD2D;

// Direct2D and DirectWrite for the Direct2D canvas (TLfsD2DCanvas), for every Delphi version
// (Delphi 7 included): the interfaces, records and constants the canvas uses.
//
// A COM call goes through the method's slot in the interface, so every method up to the
// last one used is declared, in the order of the SDK headers (d2d1.h, dwrite.h). Methods
// the canvas does not call are placeholders: a leading underscore and no parameters; they
// keep the slots in place and are never called.
//
// d2d1.dll and dwrite.dll are loaded on first use, not when the program starts: a program
// still starts where Direct2D is missing (Windows XP), and LfsD2DAvailable tells.

interface

uses
  Windows;

const
  D2D1_FACTORY_TYPE_SINGLE_THREADED = 0;
  D2D1_RENDER_TARGET_TYPE_DEFAULT = 0;
  D2D1_RENDER_TARGET_USAGE_NONE = 0;
  D2D1_FEATURE_LEVEL_DEFAULT = 0;
  D2D1_PRESENT_OPTIONS_NONE = 0;
  D2D1_PRESENT_OPTIONS_IMMEDIATELY = 2; // no wait for the display's refresh
  D2D1_ALPHA_MODE_UNKNOWN = 0;
  D2D1_ALPHA_MODE_PREMULTIPLIED = 1;
  DXGI_FORMAT_UNKNOWN = 0;
  DXGI_FORMAT_B8G8R8A8_UNORM = 87;
  D2D1_LINE_JOIN_MITER = 0;
  D2D1_LINE_JOIN_ROUND = 2;
  D2D1_CAP_STYLE_FLAT = 0;
  D2D1_CAP_STYLE_SQUARE = 1;
  D2D1_CAP_STYLE_ROUND = 2;
  D2D1_DASH_STYLE_SOLID = 0;
  D2D1_DASH_STYLE_CUSTOM = 5;
  D2D1_GAMMA_2_2 = 0;
  D2D1_EXTEND_MODE_CLAMP = 0;
  D2D1_ANTIALIAS_MODE_PER_PRIMITIVE = 0;
  D2D1_LAYER_OPTIONS_NONE = 0;
  D2D1_BITMAP_INTERPOLATION_MODE_LINEAR = 1;
  D2D1_FILL_MODE_ALTERNATE = 0;
  D2D1_FILL_MODE_WINDING = 1;
  D2D1_FIGURE_BEGIN_FILLED = 0;
  D2D1_FIGURE_END_OPEN = 0;
  D2D1_FIGURE_END_CLOSED = 1;
  D2D1_DRAW_TEXT_OPTIONS_NONE = 0;
  D2D1_DRAW_TEXT_OPTIONS_NO_SNAP = 1;

  DWRITE_FACTORY_TYPE_SHARED = 0;
  DWRITE_FONT_WEIGHT_NORMAL = 400;
  DWRITE_FONT_WEIGHT_BOLD = 700;
  DWRITE_FONT_STYLE_NORMAL = 0;
  DWRITE_FONT_STYLE_ITALIC = 2;
  DWRITE_FONT_STRETCH_NORMAL = 5;

  IID_ID2D1Factory: TGUID = '{06152247-6f50-465a-9245-118bfd3b6007}';
  IID_IDWriteFactory: TGUID = '{b859ee5a-d838-4b5b-a2e8-1adc7d93db48}';

type
  // C enumerations are 32 bits
  D2D1_ENUM = Cardinal;

  TD2DPoint2f = record
    x, y: Single;
  end;
  PD2D1Point2F = ^TD2DPoint2f;

  TD2DSizeU = record
    width, height: Cardinal;
  end;

  TD2D1RectF = record
    left, top, right, bottom: Single;
  end;

  TD2D1ColorF = record
    r, g, b, a: Single;
  end;

  TD2D1Ellipse = record
    point: TD2DPoint2f;
    radiusX, radiusY: Single;
  end;

  // X * _11 + Y * _21 + _31 across, X * _12 + Y * _22 + _32 down
  TD2D1Matrix3x2F = record
    _11, _12, _21, _22, _31, _32: Single;
  end;

  TD2D1GradientStop = record
    position: Single;
    color: TD2D1ColorF;
  end;
  PD2D1GradientStop = ^TD2D1GradientStop;

  TD2D1LinearGradientBrushProperties = record
    startPoint, endPoint: TD2DPoint2f;
  end;

  TD2D1RadialGradientBrushProperties = record
    center, gradientOriginOffset: TD2DPoint2f;
    radiusX, radiusY: Single;
  end;

  TD2D1PixelFormat = record
    format: D2D1_ENUM; // DXGI_FORMAT
    alphaMode: D2D1_ENUM;
  end;

  TD2D1BitmapProperties = record
    pixelFormat: TD2D1PixelFormat;
    dpiX, dpiY: Single;
  end;

  TD2D1RenderTargetProperties = record
    _type: D2D1_ENUM;
    pixelFormat: TD2D1PixelFormat;
    dpiX, dpiY: Single;
    usage: D2D1_ENUM;
    minLevel: D2D1_ENUM;
  end;

  TD2D1HwndRenderTargetProperties = record
    hwnd: HWND;
    pixelSize: TD2DSizeU;
    presentOptions: D2D1_ENUM;
  end;

  TD2D1StrokeStyleProperties = record
    startCap, endCap, dashCap, lineJoin: D2D1_ENUM;
    miterLimit: Single;
    dashStyle: D2D1_ENUM;
    dashOffset: Single;
  end;

  TDwriteTextMetrics = record
    left, top, width, widthIncludingTrailingWhitespace, height, layoutWidth, layoutHeight: Single;
    maxBidiReorderingDepth, lineCount: Cardinal;
  end;

  // Part of a text, in characters
  TDWriteTextRange = record
    startPosition, length: Cardinal;
  end;

  ID2D1Factory = interface;

  ID2D1Resource = interface(IUnknown)
    ['{2cd90691-12e2-11dc-9fed-001143a055f9}']
    procedure _GetFactory; stdcall;
  end;

  ID2D1Brush = interface(ID2D1Resource)
    ['{2cd906a8-12e2-11dc-9fed-001143a055f9}']
    procedure _SetOpacity; stdcall;
    procedure _SetTransform; stdcall;
    procedure _GetOpacity; stdcall;
    procedure _GetTransform; stdcall;
  end;

  ID2D1SolidColorBrush = interface(ID2D1Brush)
    ['{2cd906a9-12e2-11dc-9fed-001143a055f9}']
    procedure SetColor(const color: TD2D1ColorF); stdcall;
  end;

  ID2D1Geometry = interface(ID2D1Resource)
    ['{2cd906a1-12e2-11dc-9fed-001143a055f9}']
    procedure _GetBounds; stdcall;
    procedure _GetWidenedBounds; stdcall;
    procedure _StrokeContainsPoint; stdcall;
    procedure _FillContainsPoint; stdcall;
    procedure _CompareWithGeometry; stdcall;
    procedure _Simplify; stdcall;
    procedure _Tessellate; stdcall;
    procedure _CombineWithGeometry; stdcall;
    procedure _Outline; stdcall;
    procedure _ComputeArea; stdcall;
    procedure _ComputeLength; stdcall;
    procedure _ComputePointAtLength; stdcall;
    procedure _Widen; stdcall;
  end;

  ID2D1SimplifiedGeometrySink = interface(IUnknown)
    ['{2cd9069e-12e2-11dc-9fed-001143a055f9}']
    procedure SetFillMode(fillMode: D2D1_ENUM); stdcall;
    procedure _SetSegmentFlags; stdcall;
    procedure BeginFigure(startPoint: TD2DPoint2f; figureBegin: D2D1_ENUM); stdcall;
    procedure AddLines(points: PD2D1Point2F; pointsCount: Cardinal); stdcall;
    procedure AddBeziers(beziers: PD2D1Point2F; beziersCount: Cardinal); stdcall; // three points each
    procedure EndFigure(figureEnd: D2D1_ENUM); stdcall;
    function Close: HResult; stdcall;
  end;

  ID2D1GeometrySink = interface(ID2D1SimplifiedGeometrySink)
    ['{2cd9069f-12e2-11dc-9fed-001143a055f9}']
  end;

  // What a layer shows: inside contentBounds and geometricMask, as much as opacity says
  TD2D1LayerParameters = record
    contentBounds: TD2D1RectF;
    geometricMask: Pointer; // ID2D1Geometry, not counted
    maskAntialiasMode: D2D1_ENUM;
    maskTransform: TD2D1Matrix3x2F;
    opacity: Single;
    opacityBrush: Pointer; // ID2D1Brush, not counted
    layerOptions: D2D1_ENUM;
  end;

  ID2D1PathGeometry = interface(ID2D1Geometry)
    ['{2cd906a5-12e2-11dc-9fed-001143a055f9}']
    function Open(out geometrySink: ID2D1GeometrySink): HResult; stdcall;
  end;

  IDWriteTextFormat = interface(IUnknown)
    ['{9c906818-31d7-4fd3-a151-7c5e225db55a}']
    procedure _SetTextAlignment; stdcall;
    procedure _SetParagraphAlignment; stdcall;
    procedure _SetWordWrapping; stdcall;
    procedure _SetReadingDirection; stdcall;
    procedure _SetFlowDirection; stdcall;
    procedure _SetIncrementalTabStop; stdcall;
    procedure _SetTrimming; stdcall;
    procedure _SetLineSpacing; stdcall;
    procedure _GetTextAlignment; stdcall;
    procedure _GetParagraphAlignment; stdcall;
    procedure _GetWordWrapping; stdcall;
    procedure _GetReadingDirection; stdcall;
    procedure _GetFlowDirection; stdcall;
    procedure _GetIncrementalTabStop; stdcall;
    procedure _GetTrimming; stdcall;
    procedure _GetLineSpacing; stdcall;
    procedure _GetFontCollection; stdcall;
    procedure _GetFontFamilyNameLength; stdcall;
    procedure _GetFontFamilyName; stdcall;
    procedure _GetFontWeight; stdcall;
    procedure _GetFontStyle; stdcall;
    procedure _GetFontStretch; stdcall;
    procedure _GetFontSize; stdcall;
    procedure _GetLocaleNameLength; stdcall;
    procedure _GetLocaleName; stdcall;
  end;

  IDWriteTextLayout = interface(IDWriteTextFormat)
    ['{53737037-6d14-410b-9bfe-0b182bb70961}']
    procedure _SetMaxWidth; stdcall;
    procedure _SetMaxHeight; stdcall;
    procedure _SetFontCollection; stdcall;
    procedure _SetFontFamilyName; stdcall;
    procedure _SetFontWeight; stdcall;
    procedure _SetFontStyle; stdcall;
    procedure _SetFontStretch; stdcall;
    procedure _SetFontSize; stdcall;
    procedure _SetUnderline; stdcall;
    procedure _SetStrikethrough; stdcall;
    // The brush of a part of the text, nil for that of DrawTextLayout
    function SetDrawingEffect(const drawingEffect: IUnknown; textRange: TDWriteTextRange): HResult; stdcall;
    procedure _SetInlineObject; stdcall;
    procedure _SetTypography; stdcall;
    procedure _SetLocaleName; stdcall;
    procedure _GetMaxWidth; stdcall;
    procedure _GetMaxHeight; stdcall;
    procedure _LayoutGetFontCollection; stdcall;
    procedure _LayoutGetFontFamilyNameLength; stdcall;
    procedure _LayoutGetFontFamilyName; stdcall;
    procedure _LayoutGetFontWeight; stdcall;
    procedure _LayoutGetFontStyle; stdcall;
    procedure _LayoutGetFontStretch; stdcall;
    procedure _LayoutGetFontSize; stdcall;
    procedure _GetUnderline; stdcall;
    procedure _GetStrikethrough; stdcall;
    procedure _GetDrawingEffect; stdcall;
    procedure _GetInlineObject; stdcall;
    procedure _GetTypography; stdcall;
    procedure _LayoutGetLocaleNameLength; stdcall;
    procedure _LayoutGetLocaleName; stdcall;
    procedure _Draw; stdcall;
    procedure _GetLineMetrics; stdcall;
    function GetMetrics(var textMetrics: TDwriteTextMetrics): HResult; stdcall;
  end;

  ID2D1RenderTarget = interface(ID2D1Resource)
    ['{2cd90694-12e2-11dc-9fed-001143a055f9}']
    function CreateBitmap(size: TD2DSizeU; srcData: Pointer; pitch: Cardinal;
      const bitmapProperties: TD2D1BitmapProperties; out bitmap: IUnknown): HResult; stdcall;
    procedure _CreateBitmapFromWicBitmap; stdcall;
    procedure _CreateSharedBitmap; stdcall;
    procedure _CreateBitmapBrush; stdcall;
    function CreateSolidColorBrush(const color: TD2D1ColorF; brushProperties: Pointer;
      out solidColorBrush: ID2D1SolidColorBrush): HResult; stdcall;
    function CreateGradientStopCollection(gradientStops: PD2D1GradientStop; gradientStopsCount: Cardinal;
      colorInterpolationGamma, extendMode: D2D1_ENUM; out gradientStopCollection: IUnknown): HResult; stdcall;
    function CreateLinearGradientBrush(const properties: TD2D1LinearGradientBrushProperties;
      brushProperties: Pointer; const gradientStopCollection: IUnknown; out brush: ID2D1Brush): HResult; stdcall;
    function CreateRadialGradientBrush(const properties: TD2D1RadialGradientBrushProperties;
      brushProperties: Pointer; const gradientStopCollection: IUnknown; out brush: ID2D1Brush): HResult; stdcall;
    // desiredSize nil: as large as this one; the pixels and their format as this one's when nil
    function CreateCompatibleRenderTarget(desiredSize, desiredPixelSize, desiredFormat: Pointer; options: D2D1_ENUM;
      out bitmapRenderTarget: IUnknown): HResult; stdcall;
    function CreateLayer(size: Pointer; out layer: IUnknown): HResult; stdcall;
    procedure _CreateMesh; stdcall;
    procedure DrawLine(point0, point1: TD2DPoint2f; const brush: ID2D1Brush; strokeWidth: Single;
      const strokeStyle: IUnknown); stdcall;
    procedure DrawRectangle(const rect: TD2D1RectF; const brush: ID2D1Brush; strokeWidth: Single;
      const strokeStyle: IUnknown); stdcall;
    procedure FillRectangle(const rect: TD2D1RectF; const brush: ID2D1Brush); stdcall;
    procedure _DrawRoundedRectangle; stdcall;
    procedure _FillRoundedRectangle; stdcall;
    procedure DrawEllipse(const ellipse: TD2D1Ellipse; const brush: ID2D1Brush; strokeWidth: Single;
      const strokeStyle: IUnknown); stdcall;
    procedure FillEllipse(const ellipse: TD2D1Ellipse; const brush: ID2D1Brush); stdcall;
    procedure DrawGeometry(const geometry: ID2D1Geometry; const brush: ID2D1Brush; strokeWidth: Single;
      const strokeStyle: IUnknown); stdcall;
    procedure FillGeometry(const geometry: ID2D1Geometry; const brush: ID2D1Brush;
      const opacityBrush: ID2D1Brush); stdcall;
    procedure _FillMesh; stdcall;
    procedure _FillOpacityMask; stdcall;
    procedure DrawBitmap(const bitmap: IUnknown; const destinationRectangle: TD2D1RectF; opacity: Single;
      interpolationMode: D2D1_ENUM; sourceRectangle: Pointer); stdcall;
    procedure _DrawText; stdcall;
    procedure DrawTextLayout(origin: TD2DPoint2f; const textLayout: IDWriteTextLayout;
      const defaultForegroundBrush: ID2D1Brush; options: D2D1_ENUM); stdcall;
    procedure _DrawGlyphRun; stdcall;
    procedure SetTransform(const transform: TD2D1Matrix3x2F); stdcall;
    procedure _GetTransform; stdcall;
    procedure _SetAntialiasMode; stdcall;
    procedure _GetAntialiasMode; stdcall;
    procedure _SetTextAntialiasMode; stdcall;
    procedure _GetTextAntialiasMode; stdcall;
    procedure _SetTextRenderingParams; stdcall;
    procedure _GetTextRenderingParams; stdcall;
    procedure _SetTags; stdcall;
    procedure _GetTags; stdcall;
    procedure PushLayer(const layerParameters: TD2D1LayerParameters; const layer: IUnknown); stdcall;
    procedure PopLayer; stdcall;
    procedure _Flush; stdcall;
    procedure _SaveDrawingState; stdcall;
    procedure _RestoreDrawingState; stdcall;
    procedure _PushAxisAlignedClip; stdcall;
    procedure _PopAxisAlignedClip; stdcall;
    procedure Clear(const clearColor: TD2D1ColorF); stdcall;
    procedure BeginDraw; stdcall;
    function EndDraw(tag1: Pointer; tag2: Pointer): HResult; stdcall;
    procedure _GetPixelFormat; stdcall;
    procedure _SetDpi; stdcall;
    procedure _GetDpi; stdcall;
    procedure _GetSize; stdcall;
    procedure _GetPixelSize; stdcall;
    procedure _GetMaximumBitmapSize; stdcall;
    procedure _IsSupported; stdcall;
  end;

  // Draws into a bitmap for the render target that made it
  ID2D1BitmapRenderTarget = interface(ID2D1RenderTarget)
    ['{2cd90695-12e2-11dc-9fed-001143a055f9}']
    function GetBitmap(out bitmap: IUnknown): HResult; stdcall;
  end;

  ID2D1HwndRenderTarget = interface(ID2D1RenderTarget)
    ['{2cd90698-12e2-11dc-9fed-001143a055f9}']
    procedure _CheckWindowState; stdcall;
    function Resize(var pixelSize: TD2DSizeU): HResult; stdcall; // const D2D1_SIZE_U *
  end;

  // Draws on a device context of GDI's, that of BindDC until the next one
  ID2D1DCRenderTarget = interface(ID2D1RenderTarget)
    ['{1c51bc64-de61-46fd-9899-63a5d8f03950}']
    function BindDC(hDC: HDC; const subRect: TRect): HResult; stdcall;
  end;

  ID2D1Factory = interface(IUnknown)
    ['{06152247-6f50-465a-9245-118bfd3b6007}']
    procedure _ReloadSystemMetrics; stdcall;
    procedure _GetDesktopDpi; stdcall;
    procedure _CreateRectangleGeometry; stdcall;
    procedure _CreateRoundedRectangleGeometry; stdcall;
    procedure _CreateEllipseGeometry; stdcall;
    procedure _CreateGeometryGroup; stdcall;
    procedure _CreateTransformedGeometry; stdcall;
    function CreatePathGeometry(out pathGeometry: ID2D1PathGeometry): HResult; stdcall;
    function CreateStrokeStyle(const strokeStyleProperties: TD2D1StrokeStyleProperties; dashes: Pointer;
      dashesCount: Cardinal; out strokeStyle: IUnknown): HResult; stdcall;
    procedure _CreateDrawingStateBlock; stdcall;
    procedure _CreateWicBitmapRenderTarget; stdcall;
    function CreateHwndRenderTarget(const renderTargetProperties: TD2D1RenderTargetProperties;
      const hwndRenderTargetProperties: TD2D1HwndRenderTargetProperties;
      out hwndRenderTarget: ID2D1HwndRenderTarget): HResult; stdcall;
    procedure _CreateDxgiSurfaceRenderTarget; stdcall;
    function CreateDCRenderTarget(const renderTargetProperties: TD2D1RenderTargetProperties;
      out dcRenderTarget: ID2D1DCRenderTarget): HResult; stdcall;
  end;

  IDWriteFactory = interface(IUnknown)
    ['{b859ee5a-d838-4b5b-a2e8-1adc7d93db48}']
    procedure _GetSystemFontCollection; stdcall;
    procedure _CreateCustomFontCollection; stdcall;
    procedure _RegisterFontCollectionLoader; stdcall;
    procedure _UnregisterFontCollectionLoader; stdcall;
    procedure _CreateFontFileReference; stdcall;
    procedure _CreateCustomFontFileReference; stdcall;
    procedure _CreateFontFace; stdcall;
    procedure _CreateRenderingParams; stdcall;
    procedure _CreateMonitorRenderingParams; stdcall;
    procedure _CreateCustomRenderingParams; stdcall;
    procedure _RegisterFontFileLoader; stdcall;
    procedure _UnregisterFontFileLoader; stdcall;
    function CreateTextFormat(fontFamilyName: PWideChar; const fontCollection: IUnknown;
      fontWeight, fontStyle, fontStretch: D2D1_ENUM; fontSize: Single; localeName: PWideChar;
      out textFormat: IDWriteTextFormat): HResult; stdcall;
    procedure _CreateTypography; stdcall;
    procedure _GetGdiInterop; stdcall;
    function CreateTextLayout(text: PWideChar; textLength: Cardinal; const textFormat: IDWriteTextFormat;
      maxWidth, maxHeight: Single; out textLayout: IDWriteTextLayout): HResult; stdcall;
  end;

// Whether d2d1.dll and dwrite.dll can be used (loads them)
function LfsD2DAvailable: boolean;
// The factories every canvas uses, made at first use, for the main thread: what does not belong to a render target
// (geometries, stroke styles, texts laid out) serves all of them. nil where the library is missing
function LfsD2DFactory: ID2D1Factory;
function LfsDWriteFactory: IDWriteFactory;

function D2D1PointF(x, y: Single): TD2DPoint2f;
function D2D1SizeU(width, height: Cardinal): TD2DSizeU;
function D2D1ColorF(r, g, b, a: Single): TD2D1ColorF;
function D2D1Ellipse(const point: TD2DPoint2f; radiusX, radiusY: Single): TD2D1Ellipse;
// Default render target: any pixel format, the system DPI, hardware or software
function D2D1RenderTargetProperties: TD2D1RenderTargetProperties;
// ... with an alpha, and pixels for units whatever Windows' scale is
function LfsD2DPixelTarget: TD2D1RenderTargetProperties;
function D2D1HwndRenderTargetProperties(hwnd: HWND; const pixelSize: TD2DSizeU): TD2D1HwndRenderTargetProperties;

implementation

type
  TD2D1CreateFactory = function(factoryType: D2D1_ENUM; const riid: TGUID; factoryOptions: Pointer;
    out factory: ID2D1Factory): HResult; stdcall;
  TDWriteCreateFactory = function(factoryType: D2D1_ENUM; const iid: TGUID; out factory: IUnknown): HResult; stdcall;

var
  Bound: boolean;
  D2D1Library, DWriteLibrary: HMODULE;
  D2D1CreateFactoryProc: TD2D1CreateFactory;
  DWriteCreateFactoryProc: TDWriteCreateFactory;
  Factory2D: ID2D1Factory;
  FactoryText: IDWriteFactory;

procedure Bind;
begin
  if Bound then exit;
  Bound := true;
  D2D1Library := LoadLibrary('d2d1.dll');
  if D2D1Library <> 0 then
    @D2D1CreateFactoryProc := GetProcAddress(D2D1Library, 'D2D1CreateFactory');
  DWriteLibrary := LoadLibrary('dwrite.dll');
  if DWriteLibrary <> 0 then
    @DWriteCreateFactoryProc := GetProcAddress(DWriteLibrary, 'DWriteCreateFactory');
end;

function LfsD2DAvailable: boolean;
begin
  Bind;
  Result := Assigned(D2D1CreateFactoryProc) and Assigned(DWriteCreateFactoryProc);
end;

function LfsD2DFactory: ID2D1Factory;
begin
  if (Factory2D = nil) and LfsD2DAvailable then
    D2D1CreateFactoryProc(D2D1_FACTORY_TYPE_SINGLE_THREADED, IID_ID2D1Factory, nil, Factory2D);
  Result := Factory2D;
end;

function LfsDWriteFactory: IDWriteFactory;
var
  Factory: IUnknown;
begin
  if (FactoryText = nil) and LfsD2DAvailable and
    Succeeded(DWriteCreateFactoryProc(DWRITE_FACTORY_TYPE_SHARED, IID_IDWriteFactory, Factory)) then
    FactoryText := Factory as IDWriteFactory;
  Result := FactoryText;
end;

function D2D1PointF(x, y: Single): TD2DPoint2f;
begin
  Result.x := x;
  Result.y := y;
end;

function D2D1SizeU(width, height: Cardinal): TD2DSizeU;
begin
  Result.width := width;
  Result.height := height;
end;

function D2D1ColorF(r, g, b, a: Single): TD2D1ColorF;
begin
  Result.r := r;
  Result.g := g;
  Result.b := b;
  Result.a := a;
end;

function D2D1Ellipse(const point: TD2DPoint2f; radiusX, radiusY: Single): TD2D1Ellipse;
begin
  Result.point := point;
  Result.radiusX := radiusX;
  Result.radiusY := radiusY;
end;

function D2D1RenderTargetProperties: TD2D1RenderTargetProperties;
begin
  Result._type := D2D1_RENDER_TARGET_TYPE_DEFAULT;
  Result.pixelFormat.format := DXGI_FORMAT_UNKNOWN;
  Result.pixelFormat.alphaMode := D2D1_ALPHA_MODE_UNKNOWN;
  Result.dpiX := 0;
  Result.dpiY := 0;
  Result.usage := D2D1_RENDER_TARGET_USAGE_NONE;
  Result.minLevel := D2D1_FEATURE_LEVEL_DEFAULT;
end;

function LfsD2DPixelTarget: TD2D1RenderTargetProperties;
const
  PixelDpi = 96;
begin
  Result := D2D1RenderTargetProperties;
  Result.pixelFormat.format := DXGI_FORMAT_B8G8R8A8_UNORM;
  Result.pixelFormat.alphaMode := D2D1_ALPHA_MODE_PREMULTIPLIED;
  Result.dpiX := PixelDpi;
  Result.dpiY := PixelDpi;
end;

function D2D1HwndRenderTargetProperties(hwnd: HWND; const pixelSize: TD2DSizeU): TD2D1HwndRenderTargetProperties;
begin
  Result.hwnd := hwnd;
  Result.pixelSize := pixelSize;
  Result.presentOptions := D2D1_PRESENT_OPTIONS_NONE;
end;

initialization

finalization
  Factory2D := nil;
  FactoryText := nil;

end.
