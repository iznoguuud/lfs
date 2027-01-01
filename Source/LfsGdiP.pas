{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsGdiP;

// GDI+ for the race map's GDI+ canvas and the radar, for every Delphi version (Delphi 7
// included): the flat API functions, records and constants they use, and nothing else;
// and the off-screen surface both draw on (TLfsGPSurface).
//
// Objects are handles (pointers) created and deleted through the flat API; functions
// return a GDI+ status, Ok (0) on success. gdiplus.dll ships with every Windows since XP:
// it is linked statically, started when the program starts and shut down when it ends.

interface

uses
  Windows, SysUtils, Classes, ActiveX, {$IFDEF UNICODE} UITypes, {$ENDIF} Graphics;

const
  Ok = 0;

  UnitWorld = 0;
  UnitPoint = 3;

  FillModeAlternate = 0;
  FillModeWinding = 1;

  LineJoinRound = 2;

  SmoothingModeHighQuality = 2;
  SmoothingModeNone = 3;
  SmoothingModeAntiAlias = 4;

  InterpolationModeHighQualityBicubic = 7;
  PixelOffsetModeHighQuality = 2;

  TextRenderingHintSystemDefault = 0;
  TextRenderingHintAntiAlias = 4;

  FlushIntentionSync = 1;

  // 32 bits, premultiplied alpha, GDI-compatible
  PixelFormat32bppPARGB = $000E200B;

  StringFormatFlagsMeasureTrailingSpaces = $00000800;
  StringFormatFlagsNoWrap = $00001000;
  StringFormatFlagsNoClip = $00004000;

  FontStyleRegular = 0;
  FontStyleBold = 1;
  FontStyleItalic = 2;
  FontStyleUnderline = 4;
  FontStyleStrikeout = 8;

type
  GpStatus = Integer;
  GpGraphics = Pointer;
  GpImage = Pointer;
  GpPen = Pointer;
  GpBrush = Pointer;
  GpPath = Pointer;
  GpFont = Pointer;
  GpFontFamily = Pointer;
  GpStringFormat = Pointer;

  // $AARRGGBB
  TGPColor = Cardinal;

  TGPRectF = record
    X, Y, Width, Height: Single;
  end;
  PGPRectF = ^TGPRectF;

  // Natural alignment: the callback pointer is 8 bytes on Win64
  TGdiplusStartupInput = record
    GdiplusVersion: Cardinal;
    DebugEventCallback: Pointer;
    SuppressBackgroundThread: BOOL;
    SuppressExternalCodecs: BOOL;
  end;
  PGdiplusStartupInput = ^TGdiplusStartupInput;

  // Delphi 7's Windows unit has no ULONG_PTR; later versions declare it pointer-sized
{$IF not Declared(ULONG_PTR)}
  ULONG_PTR = LongWord;
{$IFEND}

function GdiplusStartup(out Token: ULONG_PTR; Input: PGdiplusStartupInput; Output: Pointer): GpStatus; stdcall;
procedure GdiplusShutdown(Token: ULONG_PTR); stdcall;

function GdipCreateFromHDC(DC: HDC; out Graphics: GpGraphics): GpStatus; stdcall;
function GdipGetImageGraphicsContext(Image: GpImage; out Graphics: GpGraphics): GpStatus; stdcall;
function GdipDeleteGraphics(Graphics: GpGraphics): GpStatus; stdcall;
function GdipSetSmoothingMode(Graphics: GpGraphics; Mode: Integer): GpStatus; stdcall;
function GdipSetTextRenderingHint(Graphics: GpGraphics; Mode: Integer): GpStatus; stdcall;
function GdipSetInterpolationMode(Graphics: GpGraphics; Mode: Integer): GpStatus; stdcall;
function GdipSetPixelOffsetMode(Graphics: GpGraphics; Mode: Integer): GpStatus; stdcall;
function GdipFlush(Graphics: GpGraphics; Intention: Integer): GpStatus; stdcall;
function GdipGraphicsClear(Graphics: GpGraphics; Color: TGPColor): GpStatus; stdcall;

function GdipCreateBitmapFromScan0(Width, Height, Stride, Format: Integer; Scan0: Pointer; out Bitmap: GpImage): GpStatus; stdcall;
function GdipCreateBitmapFromHBITMAP(Handle: HBITMAP; Palette: HPALETTE; out Bitmap: GpImage): GpStatus; stdcall;
function GdipLoadImageFromFile(FileName: PWideChar; out Image: GpImage): GpStatus; stdcall;
function GdipGetImageWidth(Image: GpImage; out Width: Cardinal): GpStatus; stdcall;
function GdipGetImageHeight(Image: GpImage; out Height: Cardinal): GpStatus; stdcall;
function GdipDrawImageRectI(Graphics: GpGraphics; Image: GpImage; X, Y, Width, Height: Integer): GpStatus; stdcall;
function GdipSaveImageToStream(Image: GpImage; Stream: IStream; const Encoder: TGUID; Params: Pointer): GpStatus; stdcall;
function GdipDisposeImage(Image: GpImage): GpStatus; stdcall;

function GdipCreatePen1(Color: TGPColor; Width: Single; Unit_: Integer; out Pen: GpPen): GpStatus; stdcall;
function GdipDeletePen(Pen: GpPen): GpStatus; stdcall;
function GdipSetPenWidth(Pen: GpPen; Width: Single): GpStatus; stdcall;
function GdipSetPenColor(Pen: GpPen; Color: TGPColor): GpStatus; stdcall;
function GdipSetPenLineJoin(Pen: GpPen; LineJoin: Integer): GpStatus; stdcall;

function GdipCreateSolidFill(Color: TGPColor; out Brush: GpBrush): GpStatus; stdcall;
function GdipSetSolidFillColor(Brush: GpBrush; Color: TGPColor): GpStatus; stdcall;
function GdipDeleteBrush(Brush: GpBrush): GpStatus; stdcall;

// Points: Count records of two singles (X, Y)
function GdipDrawLine(Graphics: GpGraphics; Pen: GpPen; X1, Y1, X2, Y2: Single): GpStatus; stdcall;
function GdipDrawLines(Graphics: GpGraphics; Pen: GpPen; Points: Pointer; Count: Integer): GpStatus; stdcall;
function GdipFillPolygon(Graphics: GpGraphics; Brush: GpBrush; Points: Pointer; Count, FillMode: Integer): GpStatus; stdcall;
function GdipDrawEllipse(Graphics: GpGraphics; Pen: GpPen; X, Y, Width, Height: Single): GpStatus; stdcall;
function GdipFillEllipse(Graphics: GpGraphics; Brush: GpBrush; X, Y, Width, Height: Single): GpStatus; stdcall;
function GdipDrawRectangle(Graphics: GpGraphics; Pen: GpPen; X, Y, Width, Height: Single): GpStatus; stdcall;
function GdipFillRectangle(Graphics: GpGraphics; Brush: GpBrush; X, Y, Width, Height: Single): GpStatus; stdcall;

function GdipCreatePath(FillMode: Integer; out Path: GpPath): GpStatus; stdcall;
function GdipDeletePath(Path: GpPath): GpStatus; stdcall;
function GdipAddPathArc(Path: GpPath; X, Y, Width, Height, StartAngle, SweepAngle: Single): GpStatus; stdcall;
function GdipClosePathFigure(Path: GpPath): GpStatus; stdcall;
function GdipFillPath(Graphics: GpGraphics; Brush: GpBrush; Path: GpPath): GpStatus; stdcall;
function GdipDrawPath(Graphics: GpGraphics; Pen: GpPen; Path: GpPath): GpStatus; stdcall;

function GdipCreateFontFamilyFromName(Name: PWideChar; FontCollection: Pointer; out Family: GpFontFamily): GpStatus; stdcall;
function GdipGetGenericFontFamilySansSerif(out Family: GpFontFamily): GpStatus; stdcall;
function GdipDeleteFontFamily(Family: GpFontFamily): GpStatus; stdcall;
function GdipCreateFont(Family: GpFontFamily; EmSize: Single; Style, Unit_: Integer; out Font: GpFont): GpStatus; stdcall;
function GdipDeleteFont(Font: GpFont): GpStatus; stdcall;

function GdipStringFormatGetGenericTypographic(out Format: GpStringFormat): GpStatus; stdcall;
function GdipCloneStringFormat(Format: GpStringFormat; out NewFormat: GpStringFormat): GpStatus; stdcall;
function GdipSetStringFormatFlags(Format: GpStringFormat; Flags: Integer): GpStatus; stdcall;
function GdipDeleteStringFormat(Format: GpStringFormat): GpStatus; stdcall;
function GdipMeasureString(Graphics: GpGraphics; Text: PWideChar; Length: Integer; Font: GpFont; LayoutRect: PGPRectF;
  Format: GpStringFormat; BoundingBox: PGPRectF; CodepointsFitted, LinesFilled: PInteger): GpStatus; stdcall;
function GdipDrawString(Graphics: GpGraphics; Text: PWideChar; Length: Integer; Font: GpFont; LayoutRect: PGPRectF;
  Format: GpStringFormat; Brush: GpBrush): GpStatus; stdcall;

type
  // Off-screen surface to draw on with GDI+ and copy to a DC: a 32 bits a pixel GDI DIB
  // section that a GDI+ bitmap shares. GDI+ draws into its pixels and BitBlt copies them,
  // much faster than GDI+ DrawImage.
  TLfsGPSurface = class
  private
    FSmoothingMode, FTextRenderingHint: Integer;
    FGraphics: GpGraphics;
    FBitmap: GpImage;
    FDIB: HBITMAP;
    FDC: HDC;
    FOldBitmap: HGDIOBJ;
    FWidth, FHeight: Integer; // as asked for
    FBitmapWidth, FBitmapHeight: Integer; // at least 1
    FBits: Pointer;
    procedure FreeBitmap;
  public
    // The graphics get these modes (SmoothingMode*, TextRenderingHint*) when they are made
    constructor Create(SmoothingMode, TextRenderingHint: Integer);
    destructor Destroy; override;
    // Graphics of a Width x Height surface; made anew only when the size changes, else
    // the same graphics with what was drawn and set on them
    function Graphics(Width, Height: Integer): GpGraphics;
    // The pixels to DC at 0, 0, once GDI+ finished its drawing
    procedure CopyTo(DC: HDC);
    // The pixels of another one of its size, under what is drawn from now on
    procedure CopyFrom(Source: TLfsGPSurface);
    // The pixels, once GDI+ finished its drawing: premultiplied BGRA, top-down rows of
    // Width * 4 bytes (Width at least 1)
    function Pixels: Pointer;
  end;

  // A picture of a file: PNG, JPEG, BMP or GIF. The file is not kept open
  TLfsGPPicture = class
  private
    FSurface: TLfsGPSurface;
    FWidth, FHeight, FNumber: Integer;
  public
    // An exception for a file that is none, or larger than MostPixels across or down
    constructor Create(const FileName: WideString);
    destructor Destroy; override;
    // As TLfsGPSurface.Pixels
    function Pixels: Pointer;
    property Width: Integer read FWidth;
    property Height: Integer read FHeight;
    // Another one for each picture, for a canvas that keeps it in a form of its own
    property Number: Integer read FNumber;
  end;

// TColor (BGR or system colour) to ARGB, opaque or with Opacity (0..1)
function LfsGPColor(Color: TColor; Opacity: Single = 1): TGPColor;

// The path of a rectangle whose corners are round, Radius in each. Deleted with GdipDeletePath
function LfsGPRoundRect(X, Y, Width, Height, Radius: Single): GpPath;

// Font of the name, size (points) and FontStyle* flags; where the name is not a GDI+
// font (no TrueType or OpenType outlines, as MS Sans Serif) or lacks the style, the
// generic sans serif. nil if neither can be made.
function LfsGPCreateFont(const Name: WideString; Size: Single; Style: Integer): GpFont;
// LfsGPCreateFont of a VCL font: its name, size and style
function LfsGPCreateFontOf(Font: TFont): GpFont;
// A string format for single lines measured and drawn at their exact size: typographic, no
// wrapping (a rounding difference would wrap the last word onto a second, clipped line), no
// clipping, trailing spaces measured. Deleted with GdipDeleteStringFormat.
function LfsGPCreateTextFormat: GpStringFormat;
// Bitmap written to Stream as a PNG; false when it cannot be
function LfsGPSavePng(Bitmap: Graphics.TBitmap; Stream: TStream): boolean;

implementation

const
  GdiPlusDll = 'gdiplus.dll';

function GdiplusStartup; external GdiPlusDll name 'GdiplusStartup';
procedure GdiplusShutdown; external GdiPlusDll name 'GdiplusShutdown';

function GdipCreateFromHDC; external GdiPlusDll name 'GdipCreateFromHDC';
function GdipGetImageGraphicsContext; external GdiPlusDll name 'GdipGetImageGraphicsContext';
function GdipDeleteGraphics; external GdiPlusDll name 'GdipDeleteGraphics';
function GdipSetSmoothingMode; external GdiPlusDll name 'GdipSetSmoothingMode';
function GdipSetTextRenderingHint; external GdiPlusDll name 'GdipSetTextRenderingHint';
function GdipSetInterpolationMode; external GdiPlusDll name 'GdipSetInterpolationMode';
function GdipSetPixelOffsetMode; external GdiPlusDll name 'GdipSetPixelOffsetMode';
function GdipFlush; external GdiPlusDll name 'GdipFlush';
function GdipGraphicsClear; external GdiPlusDll name 'GdipGraphicsClear';

function GdipCreateBitmapFromScan0; external GdiPlusDll name 'GdipCreateBitmapFromScan0';
function GdipCreateBitmapFromHBITMAP; external GdiPlusDll name 'GdipCreateBitmapFromHBITMAP';
function GdipLoadImageFromFile; external GdiPlusDll name 'GdipLoadImageFromFile';
function GdipGetImageWidth; external GdiPlusDll name 'GdipGetImageWidth';
function GdipGetImageHeight; external GdiPlusDll name 'GdipGetImageHeight';
function GdipDrawImageRectI; external GdiPlusDll name 'GdipDrawImageRectI';
function GdipSaveImageToStream; external GdiPlusDll name 'GdipSaveImageToStream';
function GdipDisposeImage; external GdiPlusDll name 'GdipDisposeImage';

function GdipCreatePen1; external GdiPlusDll name 'GdipCreatePen1';
function GdipDeletePen; external GdiPlusDll name 'GdipDeletePen';
function GdipSetPenWidth; external GdiPlusDll name 'GdipSetPenWidth';
function GdipSetPenColor; external GdiPlusDll name 'GdipSetPenColor';
function GdipSetPenLineJoin; external GdiPlusDll name 'GdipSetPenLineJoin';

function GdipCreateSolidFill; external GdiPlusDll name 'GdipCreateSolidFill';
function GdipSetSolidFillColor; external GdiPlusDll name 'GdipSetSolidFillColor';
function GdipDeleteBrush; external GdiPlusDll name 'GdipDeleteBrush';

function GdipDrawLine; external GdiPlusDll name 'GdipDrawLine';
function GdipDrawLines; external GdiPlusDll name 'GdipDrawLines';
function GdipFillPolygon; external GdiPlusDll name 'GdipFillPolygon';
function GdipDrawEllipse; external GdiPlusDll name 'GdipDrawEllipse';
function GdipFillEllipse; external GdiPlusDll name 'GdipFillEllipse';
function GdipDrawRectangle; external GdiPlusDll name 'GdipDrawRectangle';
function GdipFillRectangle; external GdiPlusDll name 'GdipFillRectangle';

function GdipCreatePath; external GdiPlusDll name 'GdipCreatePath';
function GdipDeletePath; external GdiPlusDll name 'GdipDeletePath';
function GdipAddPathArc; external GdiPlusDll name 'GdipAddPathArc';
function GdipClosePathFigure; external GdiPlusDll name 'GdipClosePathFigure';
function GdipFillPath; external GdiPlusDll name 'GdipFillPath';
function GdipDrawPath; external GdiPlusDll name 'GdipDrawPath';

function GdipCreateFontFamilyFromName; external GdiPlusDll name 'GdipCreateFontFamilyFromName';
function GdipGetGenericFontFamilySansSerif; external GdiPlusDll name 'GdipGetGenericFontFamilySansSerif';
function GdipDeleteFontFamily; external GdiPlusDll name 'GdipDeleteFontFamily';
function GdipCreateFont; external GdiPlusDll name 'GdipCreateFont';
function GdipDeleteFont; external GdiPlusDll name 'GdipDeleteFont';

function GdipStringFormatGetGenericTypographic; external GdiPlusDll name 'GdipStringFormatGetGenericTypographic';
function GdipCloneStringFormat; external GdiPlusDll name 'GdipCloneStringFormat';
function GdipSetStringFormatFlags; external GdiPlusDll name 'GdipSetStringFormatFlags';
function GdipDeleteStringFormat; external GdiPlusDll name 'GdipDeleteStringFormat';
function GdipMeasureString; external GdiPlusDll name 'GdipMeasureString';
function GdipDrawString; external GdiPlusDll name 'GdipDrawString';

function LfsGPColor(Color: TColor; Opacity: Single = 1): TGPColor;
var
  RGB: Cardinal;
begin
  RGB := Cardinal(ColorToRGB(Color));
  Result := (Cardinal(Round(Opacity * 255)) shl 24) or ((RGB and $FF) shl 16) or (RGB and $FF00) or ((RGB shr 16) and $FF);
end;

function LfsGPRoundRect(X, Y, Width, Height, Radius: Single): GpPath;
var
  D: Single;
begin
  D := 2 * Radius;
  GdipCreatePath(FillModeAlternate, Result);
  GdipAddPathArc(Result, X, Y, D, D, 180, 90);
  GdipAddPathArc(Result, X + Width - D, Y, D, D, 270, 90);
  GdipAddPathArc(Result, X + Width - D, Y + Height - D, D, D, 0, 90);
  GdipAddPathArc(Result, X, Y + Height - D, D, D, 90, 90);
  GdipClosePathFigure(Result);
end;

// Font of the family, or nil
function CreateFontOf(Family: GpFontFamily; Size: Single; Style: Integer): GpFont;
begin
  if GdipCreateFont(Family, Size, Style, UnitPoint, Result) <> Ok then
    Result := nil;
  GdipDeleteFontFamily(Family);
end;

function LfsGPCreateFont(const Name: WideString; Size: Single; Style: Integer): GpFont;
var
  Family: GpFontFamily;
begin
  Result := nil;
  if GdipCreateFontFamilyFromName(PWideChar(Name), nil, Family) = Ok then
    Result := CreateFontOf(Family, Size, Style);
  if (Result = nil) and (GdipGetGenericFontFamilySansSerif(Family) = Ok) then
    Result := CreateFontOf(Family, Size, Style);
end;

function LfsGPCreateFontOf(Font: TFont): GpFont;
var
  Style: Integer;
begin
  Style := FontStyleRegular;
  if fsBold in Font.Style then Style := Style or FontStyleBold;
  if fsItalic in Font.Style then Style := Style or FontStyleItalic;
  if fsUnderline in Font.Style then Style := Style or FontStyleUnderline;
  if fsStrikeOut in Font.Style then Style := Style or FontStyleStrikeout;
  Result := LfsGPCreateFont(Font.Name, Font.Size, Style);
end;

function LfsGPCreateTextFormat: GpStringFormat;
var
  Typographic: GpStringFormat;
begin
  GdipStringFormatGetGenericTypographic(Typographic);
  GdipCloneStringFormat(Typographic, Result);
  GdipSetStringFormatFlags(Result, StringFormatFlagsMeasureTrailingSpaces or StringFormatFlagsNoWrap or StringFormatFlagsNoClip);
end;

{ TLfsGPSurface }

constructor TLfsGPSurface.Create(SmoothingMode, TextRenderingHint: Integer);
begin
  inherited Create;
  FSmoothingMode := SmoothingMode;
  FTextRenderingHint := TextRenderingHint;
end;

destructor TLfsGPSurface.Destroy;
begin
  FreeBitmap;
  inherited;
end;

procedure TLfsGPSurface.FreeBitmap;
begin
  if FGraphics <> nil then
    begin
      GdipDeleteGraphics(FGraphics);
      FGraphics := nil;
    end;
  if FBitmap <> nil then
    begin
      GdipDisposeImage(FBitmap);
      FBitmap := nil;
    end;
  if FDC <> 0 then
    begin
      SelectObject(FDC, FOldBitmap);
      DeleteDC(FDC);
      FDC := 0;
    end;
  if FDIB <> 0 then
    begin
      DeleteObject(FDIB);
      FDIB := 0;
      FBits := nil;
    end;
end;

function TLfsGPSurface.Graphics(Width, Height: Integer): GpGraphics;
var
  Info: TBitmapInfo;
  Bits: Pointer;
begin
  if (FBitmap = nil) or (FWidth <> Width) or (FHeight <> Height) then
    begin
      FreeBitmap;
      FWidth := Width;
      FHeight := Height;
      if Width < 1 then FBitmapWidth := 1 else FBitmapWidth := Width;
      if Height < 1 then FBitmapHeight := 1 else FBitmapHeight := Height;
      // 32 bits a pixel, top-down: the rows GDI+ expects
      FillChar(Info, SizeOf(Info), 0);
      Info.bmiHeader.biSize := SizeOf(Info.bmiHeader);
      Info.bmiHeader.biWidth := FBitmapWidth;
      Info.bmiHeader.biHeight := -FBitmapHeight;
      Info.bmiHeader.biPlanes := 1;
      Info.bmiHeader.biBitCount := 32;
      Info.bmiHeader.biCompression := BI_RGB;
      FDIB := CreateDIBSection(0, Info, DIB_RGB_COLORS, Bits, 0, 0);
      FBits := Bits;
      FDC := CreateCompatibleDC(0);
      FOldBitmap := SelectObject(FDC, FDIB);
      // Premultiplied alpha is the fastest format to draw into; the surface is opaque
      GdipCreateBitmapFromScan0(FBitmapWidth, FBitmapHeight, FBitmapWidth * 4, PixelFormat32bppPARGB, Bits, FBitmap);
      GdipGetImageGraphicsContext(FBitmap, FGraphics);
      GdipSetTextRenderingHint(FGraphics, FTextRenderingHint);
      GdipSetSmoothingMode(FGraphics, FSmoothingMode);
    end;
  Result := FGraphics;
end;

// GDI+ may batch its drawing: it is finished before the pixels are copied
procedure TLfsGPSurface.CopyTo(DC: HDC);
begin
  GdipFlush(FGraphics, FlushIntentionSync);
  BitBlt(DC, 0, 0, FBitmapWidth, FBitmapHeight, FDC, 0, 0, SRCCOPY);
end;

// GDI and GDI+ write into the same pixels: each has finished before the other goes on
procedure TLfsGPSurface.CopyFrom(Source: TLfsGPSurface);
begin
  GdipFlush(FGraphics, FlushIntentionSync);
  Source.CopyTo(FDC);
  GdiFlush;
end;

function TLfsGPSurface.Pixels: Pointer;
begin
  GdipFlush(FGraphics, FlushIntentionSync);
  Result := FBits;
end;

{ TLfsGPPicture }

var
  LastPicture: Integer = 0;

constructor TLfsGPPicture.Create(const FileName: WideString);
const
  MostPixels = 4096;
var
  Image: GpImage;
  W, H: Cardinal;
  Target: GpGraphics;
begin
  inherited Create;
  if GdipLoadImageFromFile(PWideChar(FileName), Image) <> 0 then raise Exception.Create('this is no picture');
  try
    GdipGetImageWidth(Image, W);
    GdipGetImageHeight(Image, H);
    if (W > MostPixels) or (H > MostPixels) then
      raise Exception.CreateFmt('the picture has %d x %d pixels, %d are the most', [W, H, MostPixels]);
    FWidth := W;
    FHeight := H;
    FSurface := TLfsGPSurface.Create(SmoothingModeNone, TextRenderingHintAntiAlias);
    Target := FSurface.Graphics(FWidth, FHeight);
    GdipGraphicsClear(Target, 0);
    GdipDrawImageRectI(Target, Image, 0, 0, FWidth, FHeight);
  finally
    GdipDisposeImage(Image);
  end;
  Inc(LastPicture);
  FNumber := LastPicture;
end;

destructor TLfsGPPicture.Destroy;
begin
  FSurface.Free;
  inherited;
end;

function TLfsGPPicture.Pixels: Pointer;
begin
  Result := FSurface.Pixels;
end;

function LfsGPSavePng(Bitmap: Graphics.TBitmap; Stream: TStream): boolean;
const
  PngEncoder: TGUID = '{557CF406-1A04-11D3-9A73-0000F81EF32E}';
var
  Image: GpImage;
begin
  Result := GdipCreateBitmapFromHBITMAP(Bitmap.Handle, Bitmap.Palette, Image) = 0;
  if not Result then exit;
  try
    Result := GdipSaveImageToStream(Image, TStreamAdapter.Create(Stream), PngEncoder, nil) = 0;
  finally
    GdipDisposeImage(Image);
  end;
end;

var
  StartupInput: TGdiplusStartupInput;
  Token: ULONG_PTR;

initialization
  StartupInput.GdiplusVersion := 1;
  GdiplusStartup(Token, @StartupInput, nil);

finalization
  GdiplusShutdown(Token);

end.
