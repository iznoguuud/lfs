{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsGLCanvas;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Classes, Graphics, Controls, SysUtils, Math, LfsTypes, LfsCanvas, LfsOpenGL;

type
  // One character: its bitmap relative to the pen position on the baseline, and where
  // the bitmap is in its texture
  TLfsGLGlyph = record
    Texture: GLuint;
    Left, Top: Integer; // Top is above the baseline
    Width, Height: Integer;
    Advance: Integer;
    U0, V0, U1, V1: Single;
  end;
  PLfsGLGlyph = ^TLfsGLGlyph;

  // Anti-aliased glyphs of one font: characters 32..255 packed in one alpha texture,
  // other characters each in their own texture, built on first use.
  // The font must be selected into the DC passed to the methods.
  TLfsGLFont = class
  private
    FAscent, FHeight: Integer;
    FAtlas: GLuint;
    FGlyphs: array[0..255] of TLfsGLGlyph;
    FExtraChars: array of WideChar;
    FExtraGlyphs: array of TLfsGLGlyph;
  public
    constructor Create(DC: HDC);
    destructor Destroy; override;
    function Glyph(DC: HDC; C: WideChar): PLfsGLGlyph;
    function TextWidth(DC: HDC; const Text: WideString): Integer;
    property Ascent: Integer read FAscent;
    property Height: Integer read FHeight;
  end;

  TLfsGLCanvas = class(TLfsCanvas)
  private
    FContext: TLfsGLContext;
    FDC: HDC; // the context's
    FCenters: TLfsPointArray; // ellipses' line; FillStrip's outline (closed: the last and first two again)
    FOutlineAt: TLfsIntPointArray; // FillStrip: where Left[i] (X) and Right[i] (Y) are in the outline
    FTextFont: TLfsGLFont; // MeasureText: the font of the text
    procedure SetupOpenGL;
    procedure CleanupOpenGL;
    procedure SetupViewport;
    function CreateFont(Font: TFont): TObject;
    procedure EllipseOutline(Point: TLfsPoint; RadiusX, RadiusY: single);
    procedure EvenHalfWidths(Half: single; Count: Integer);
    procedure RectangleVertices(Rect: TLfsRect);
    procedure SetColor(Color: TColor);
  protected
    class function SnappedShapes: TLfsCanvasShapes; override;
    procedure StrokeLine(StartPoint, EndPoint: TLfsPoint; PenSize: single; PenColor: TColor); override;
    procedure FillEllipse(Point: TLfsPoint; RadiusX, RadiusY: single; Color: TColor; Opacity: single); override;
    procedure StrokeEllipse(Point: TLfsPoint; RadiusX, RadiusY, PenSize: single; PenColor: TColor); override;
    procedure FillRectangle(Rect: TLfsRect; Color: TColor); override;
    procedure StrokeRectangle(Rect: TLfsRect; PenSize: single; PenColor: TColor); override;
    function MeasureText(const Text: WideString; Font: TFont): TLfsSize; override;
    function TextOrigin(Point: TLfsPoint; PixelSnap: boolean): TLfsPoint; override;
    procedure RenderText(const Text: WideString; Origin: TLfsPoint; Font: TFont); override;
    procedure DrawLines(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor); override;
    procedure FillRibbon(const Centers, Normals: array of TLfsPoint; const Halves: array of Single; Count: Integer; Color: TColor); override;
  public
    constructor Create(Control: TCustomControl); override;
    class function DrawsOnWindow: boolean; override;
    destructor Destroy; override;
    procedure BeginPaint(Canvas: TCanvas); override;
    procedure EndPaint(Canvas: TCanvas); override;
    procedure Resize; override;
    procedure FillStrip(const Left, Right: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single = 1); override;
    procedure Clear(Color: TColor); override;
  end;

implementation

const
  EllipseSegments = 64;

  IdentityMat: TMat2 = (
    eM11: (fract: 0; value: 1); eM12: (fract: 0; value: 0);
    eM21: (fract: 0; value: 0); eM22: (fract: 0; value: 1));

type
  // Cross-section of an anti-aliased shape (EdgeProfile): offsets from its centre line, from
  // one side to the other, and the alpha at each; three bands between them
  TLfsGLProfile = record
    Offsets, Alphas: array[0..3] of Single;
  end;

var
  // Unit circle, computed once at start-up; the last point is the first again
  EllipseNormals: array[0..EllipseSegments] of TLfsPoint;

// Alpha texture (OpenGL 1.1: power of two sizes). Linear filtering: text at a fractional
// position is interpolated, so it moves smoothly; at whole pixels it samples texel centres
// exactly. Glyphs are kept one empty texel apart, so nothing bleeds in.
function CreateAlphaTexture(Width, Height: Integer; Bits: Pointer): GLuint;
begin
  Result := LfsGLNewTexture(GL_LINEAR, GL_LINEAR, GL_CLAMP);
  glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
  glTexImage2D(GL_TEXTURE_2D, 0, GL_ALPHA, Width, Height, 0, GL_ALPHA, GL_UNSIGNED_BYTE, Bits);
end;

// Anti-aliased bitmap of one character in the font selected into DC: grey levels
// 0..255, Width * Height bytes, top row first. A blank character (space) has no bitmap.
procedure RasterizeGlyph(DC: HDC; C: WideChar; var Glyph: TLfsGLGlyph; var Bits: TLfsByteArray);
var
  gm: TGlyphMetrics;
  Size: DWORD;
  Raw: array of Byte;
  Pitch, x, y: Integer;
begin
  FillChar(Glyph, SizeOf(Glyph), 0);
  SetLength(Bits, 0);
  if GetGlyphOutlineW(DC, Word(C), GGO_METRICS, gm, 0, nil, IdentityMat) = GDI_ERROR then exit;
  Glyph.Advance := gm.gmCellIncX;
  Size := GetGlyphOutlineW(DC, Word(C), GGO_GRAY8_BITMAP, gm, 0, nil, IdentityMat);
  if (Size = 0) or (Size = GDI_ERROR) then exit;
  SetLength(Raw, Size);
  GetGlyphOutlineW(DC, Word(C), GGO_GRAY8_BITMAP, gm, Size, @Raw[0], IdentityMat);
  Glyph.Left := gm.gmptGlyphOrigin.X;
  Glyph.Top := gm.gmptGlyphOrigin.Y;
  Glyph.Width := gm.gmBlackBoxX;
  Glyph.Height := gm.gmBlackBoxY;
  Pitch := (Glyph.Width + 3) and not 3; // GGO rows are DWORD aligned
  SetLength(Bits, Glyph.Width * Glyph.Height);
  for y := 0 to Glyph.Height - 1 do
    for x := 0 to Glyph.Width - 1 do
      Bits[y * Glyph.Width + x] := Raw[y * Pitch + x] * 255 div 64; // GGO_GRAY8: 0..64
end;

// The glyph's bitmap Bits into the texture pixels Tex (TexWidth x TexHeight) at X, Y, and
// the glyph's texture coordinates there
procedure PlaceGlyph(var Glyph: TLfsGLGlyph; const Bits: TLfsByteArray; var Tex: TLfsByteArray; TexWidth, TexHeight, X, Y: Integer);
var
  Row: Integer;
begin
  for Row := 0 to Glyph.Height - 1 do
    Move(Bits[Row * Glyph.Width], Tex[(Y + Row) * TexWidth + X], Glyph.Width);
  Glyph.U0 := X / TexWidth;
  Glyph.V0 := Y / TexHeight;
  Glyph.U1 := (X + Glyph.Width) / TexWidth;
  Glyph.V1 := (Y + Glyph.Height) / TexHeight;
end;

{ TLfsGLFont }

constructor TLfsGLFont.Create(DC: HDC);
var
  tm: TTextMetric;
  Bits: array[32..255] of TLfsByteArray;
  Places: array[32..255] of TPoint;
  Atlas: TLfsByteArray;
  c, x, y, RowHeight, Area, MaxWidth, AtlasWidth, AtlasHeight: Integer;
begin
  inherited Create;
  GetTextMetrics(DC, tm);
  FAscent := tm.tmAscent;
  FHeight := tm.tmHeight;
  Area := 0;
  MaxWidth := 0;
  for c := Low(Bits) to High(Bits) do
    begin
      RasterizeGlyph(DC, WideChar(c), FGlyphs[c], Bits[c]);
      Inc(Area, (FGlyphs[c].Width + 1) * (FGlyphs[c].Height + 1));
      MaxWidth := Max(MaxWidth, FGlyphs[c].Width + 1);
    end;
  // Shelf packing, one pixel between glyphs
  AtlasWidth := LfsPowerOfTwo(Max(MaxWidth, Ceil(Sqrt(Area))));
  x := 0;
  y := 0;
  RowHeight := 0;
  for c := Low(Bits) to High(Bits) do
    if FGlyphs[c].Width > 0 then
      begin
        if x + FGlyphs[c].Width > AtlasWidth then
          begin
            x := 0;
            Inc(y, RowHeight + 1);
            RowHeight := 0;
          end;
        Places[c] := Point(x, y);
        Inc(x, FGlyphs[c].Width + 1);
        RowHeight := Max(RowHeight, FGlyphs[c].Height);
      end;
  AtlasHeight := LfsPowerOfTwo(y + RowHeight);
  SetLength(Atlas, AtlasWidth * AtlasHeight);
  FillChar(Atlas[0], Length(Atlas), 0);
  for c := Low(Bits) to High(Bits) do
    if FGlyphs[c].Width > 0 then
      PlaceGlyph(FGlyphs[c], Bits[c], Atlas, AtlasWidth, AtlasHeight, Places[c].X, Places[c].Y);
  FAtlas := CreateAlphaTexture(AtlasWidth, AtlasHeight, @Atlas[0]);
  for c := Low(Bits) to High(Bits) do
    FGlyphs[c].Texture := FAtlas;
end;

destructor TLfsGLFont.Destroy;
var
  i: Integer;
begin
  if FAtlas <> 0 then glDeleteTextures(1, @FAtlas);
  for i := 0 to High(FExtraGlyphs) do
    if FExtraGlyphs[i].Texture <> 0 then glDeleteTextures(1, @FExtraGlyphs[i].Texture);
  inherited;
end;

// Characters above 255 get their own texture on first use: call before glBegin.
// The result is valid until the next call.
function TLfsGLFont.Glyph(DC: HDC; C: WideChar): PLfsGLGlyph;
var
  i, TexWidth, TexHeight: Integer;
  Bits, Tex: TLfsByteArray;
begin
  if Word(C) <= 255 then
    begin
      Result := @FGlyphs[Word(C)];
      exit;
    end;
  for i := 0 to High(FExtraChars) do
    if FExtraChars[i] = C then
      begin
        Result := @FExtraGlyphs[i];
        exit;
      end;
  i := Length(FExtraChars);
  SetLength(FExtraChars, i + 1);
  SetLength(FExtraGlyphs, i + 1);
  FExtraChars[i] := C;
  Result := @FExtraGlyphs[i];
  RasterizeGlyph(DC, C, Result^, Bits);
  if Result.Width = 0 then exit;
  TexWidth := LfsPowerOfTwo(Result.Width);
  TexHeight := LfsPowerOfTwo(Result.Height);
  SetLength(Tex, TexWidth * TexHeight);
  FillChar(Tex[0], Length(Tex), 0);
  PlaceGlyph(Result^, Bits, Tex, TexWidth, TexHeight, 0, 0);
  Result.Texture := CreateAlphaTexture(TexWidth, TexHeight, @Tex[0]);
end;

// Also builds every missing glyph of Text
function TLfsGLFont.TextWidth(DC: HDC; const Text: WideString): Integer;
var
  i: Integer;
begin
  Result := 0;
  for i := 1 to Length(Text) do
    Inc(Result, Glyph(DC, Text[i]).Advance);
end;

{ TLfsGLCanvas }

constructor TLfsGLCanvas.Create(Control: TCustomControl);
begin
  inherited Create(Control);
  SetupOpenGL;
end;

destructor TLfsGLCanvas.Destroy;
begin
  // The glyph textures belong to this canvas's context: delete them while it is current
  if FContext <> nil then FContext.MakeCurrent;
  FontCache.Clear;
  CleanupOpenGL;
  inherited;
end;

class function TLfsGLCanvas.DrawsOnWindow: boolean;
begin
  Result := true;
end;

class function TLfsGLCanvas.SnappedShapes: TLfsCanvasShapes;
begin
  Result := [cshLine, cshRectangle, cshEllipse];
end;

procedure TLfsGLCanvas.SetupOpenGL;
begin
  if not Control.HandleAllocated then Exit;
  FContext := TLfsGLContext.Create(Control.Handle);
  FDC := FContext.DC;
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  if FContext.Multisample then
    glEnable(GL_MULTISAMPLE_ARB)
  else
    begin
      // Without multisampling only lines can be smoothed, where the driver supports it
      glEnable(GL_LINE_SMOOTH);
      glHint(GL_LINE_SMOOTH_HINT, GL_NICEST);
    end;
  glTexEnvi(GL_TEXTURE_ENV, GL_TEXTURE_ENV_MODE, GL_MODULATE); // text colour x glyph alpha
  SetupViewport;
end;

procedure TLfsGLCanvas.BeginPaint(Canvas: TCanvas);
begin
  if FContext <> nil then FContext.MakeCurrent; // Clear follows
end;

procedure TLfsGLCanvas.EndPaint(Canvas: TCanvas);
begin
  if FContext <> nil then FContext.SwapBuffers;
end;

procedure TLfsGLCanvas.Resize;
begin
  if FContext <> nil then FContext.MakeCurrent;
  SetupViewport;
end;

// Anti-aliasing without relying on the driver: a shape Half wide to each side of its centre
// line is opaque up to half a pixel inside each edge and fades to nothing half a pixel outside
// it, so it looks as wide as it is (GDI+'s polygons alike); a shape thinner than a pixel is
// that much fainter. Its three bands, from one side to the other: fade in, the opaque core,
// fade out.
procedure EdgeProfile(Half: single; var Profile: TLfsGLProfile);
var
  Inner, Outer, Alpha: single;
begin
  Inner := Max(Half - 0.5, 0);
  Outer := Half + 0.5;
  Alpha := Min(1, 2 * Half);
  Profile.Offsets[0] := -Outer; Profile.Alphas[0] := 0;
  Profile.Offsets[1] := -Inner; Profile.Alphas[1] := Alpha;
  Profile.Offsets[2] := Inner;  Profile.Alphas[2] := Alpha;
  Profile.Offsets[3] := Outer;  Profile.Alphas[3] := 0;
end;

// Half a pen's width: a pen thinner than a pixel draws a full pixel, so that the line stays
// as visible as the other canvases' (a 1 pixel line centred on a pixel covers exactly that pixel)
function PenHalf(PenSize: single): single;
begin
  Result := Max(PenSize, 1) / 2;
end;

// The point P + N * Offset as a vertex
procedure OffsetVertex(const P, N: TLfsPoint; Offset: single);
begin
  glVertex2f(P.X + N.X * Offset, P.Y + N.Y * Offset);
end;

// One step of a triangle strip across a band: P + N * OffsetA in alpha AlphaA, then
// P + N * OffsetB in alpha AlphaB, both times the colour's
procedure BandSpan(const P, N: TLfsPoint; OffsetA, OffsetB, AlphaA, AlphaB: single; const Color: TLfsColorF);
begin
  glColor4f(Color.R, Color.G, Color.B, AlphaA * Color.A);
  OffsetVertex(P, N, OffsetA);
  glColor4f(Color.R, Color.G, Color.B, AlphaB * Color.A);
  OffsetVertex(P, N, OffsetB);
end;

// Every point Half to each side (FHalfWidths)
procedure TLfsGLCanvas.EvenHalfWidths(Half: single; Count: Integer);
var
  i: Integer;
begin
  LfsReserve(FHalfWidths, Count);
  for i := 0 to Count - 1 do
    FHalfWidths[i] := Half;
end;

// One triangle strip per band of the edge profile along the whole centre line, offset along
// the normals (mitred: the bands of consecutive segments join without gaps or overlaps)
procedure TLfsGLCanvas.FillRibbon(const Centers, Normals: array of TLfsPoint; const Halves: array of Single; Count: Integer; Color: TColor);
var
  C: TLfsColorF;
  Profile: TLfsGLProfile;
  i, Band: Integer;
begin
  C := LfsColorF(Color, Opacity);
  for Band := 0 to 2 do
    begin
      glBegin(GL_TRIANGLE_STRIP);
      for i := 0 to Count - 1 do
        begin
          EdgeProfile(Halves[i], Profile);
          BandSpan(Centers[i], Normals[i], Profile.Offsets[Band], Profile.Offsets[Band + 1], Profile.Alphas[Band], Profile.Alphas[Band + 1], C);
        end;
      glEnd;
    end;
end;

procedure TLfsGLCanvas.StrokeLine(StartPoint, EndPoint: TLfsPoint; PenSize: single; PenColor: TColor);
var
  Points: array[0..1] of TLfsPoint;
begin
  Points[0] := StartPoint;
  Points[1] := EndPoint;
  DrawLines(Points, 2, PenSize, PenColor);
end;

procedure TLfsGLCanvas.DrawLines(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor);
begin
  if not MiterNormals(Points, Count, FNormals) then exit;
  EvenHalfWidths(PenHalf(PenSize), Count);
  FillRibbon(Points, FNormals, FHalfWidths, Count, PenColor);
end;

// Anti-aliased across its outline, as the other canvases fill a polygon (and FillEllipse an
// ellipse): the strip with every outline point half a pixel inside opaque, and a pixel wide
// band along the outline fading from there to nothing half a pixel outside, mitred at its
// corners. The outline runs down the left line and back up the right one, a point that
// repeats the one before (where the lines meet) once.
procedure TLfsGLCanvas.FillStrip(const Left, Right: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single);
const
  Fringe = 0.5; // pixels inside and outside the outline the fade spans
var
  C: TLfsColorF;
  i, m: Integer;
  Area, Side: Single;

  // The outline's next point (FCenters[1..m]) unless it repeats the one before; its place
  function AddPoint(const P: TLfsPoint): Integer;
  begin
    if (m = 0) or (P.X <> FCenters[m].X) or (P.Y <> FCenters[m].Y) then
      begin
        Inc(m);
        FCenters[m] := P;
      end;
    Result := m;
  end;

begin
  if Count < 2 then exit;
  LfsReserve(FCenters, 2 * Count + 3);
  LfsReserve(FOutlineAt, Count);
  m := 0;
  for i := 0 to Count - 1 do
    FOutlineAt[i].X := AddPoint(Left[i]);
  for i := Count - 1 downto 0 do
    FOutlineAt[i].Y := AddPoint(Right[i]);
  // Closed: a last point on the first is the first
  if (m > 1) and (FCenters[m].X = FCenters[1].X) and (FCenters[m].Y = FCenters[1].Y) then
    begin
      for i := 0 to Count - 1 do
        if FOutlineAt[i].Y = m then FOutlineAt[i].Y := 1;
      Dec(m);
    end;
  if m < 3 then exit;
  // The points 1..m with the last before them and the first two after, so that every one of
  // them, the first again at m + 1 too, has a mitred normal
  FCenters[0] := FCenters[m];
  FCenters[m + 1] := FCenters[1];
  FCenters[m + 2] := FCenters[2];
  if not MiterNormals(FCenters, m + 3, FNormals) then exit;
  // The normals point to the left of the way round: inside when it runs clockwise on the
  // screen (y down: a positive area), so Side turns them outward
  Area := 0;
  for i := 1 to m do
    Area := Area + FCenters[i].X * FCenters[i + 1].Y - FCenters[i + 1].X * FCenters[i].Y;
  if Area > 0 then Side := -1 else Side := 1;
  C := LfsColorF(Color, Self.Opacity);
  glColor4f(C.R, C.G, C.B, Opacity * C.A);
  glBegin(GL_TRIANGLE_STRIP);
  for i := 0 to Count - 1 do
    begin
      OffsetVertex(FCenters[FOutlineAt[i].X], FNormals[FOutlineAt[i].X], -Fringe * Side);
      OffsetVertex(FCenters[FOutlineAt[i].Y], FNormals[FOutlineAt[i].Y], -Fringe * Side);
    end;
  glEnd;
  glBegin(GL_TRIANGLE_STRIP);
  for i := 1 to m + 1 do
    BandSpan(FCenters[i], FNormals[i], -Fringe * Side, Fringe * Side, Opacity, 0, C);
  glEnd;
end;

// The ellipse's line in FCenters, a point for each of EllipseNormals (the directions from
// its centre)
procedure TLfsGLCanvas.EllipseOutline(Point: TLfsPoint; RadiusX, RadiusY: single);
var
  i: Integer;
begin
  LfsReserve(FCenters, Length(EllipseNormals));
  for i := 0 to High(EllipseNormals) do
    FCenters[i] := LfsPoint(Point.X + RadiusX * EllipseNormals[i].X, Point.Y + RadiusY * EllipseNormals[i].Y);
end;

// The edge profile of the smaller radius, at the ellipse's line: a fan up to where it fades,
// then the fade across the line; its alphas scaled by Opacity
procedure TLfsGLCanvas.FillEllipse(Point: TLfsPoint; RadiusX, RadiusY: single; Color: TColor; Opacity: single);
var
  C: TLfsColorF;
  Profile: TLfsGLProfile;
  Radius, Inset, Outset: single;
  i: Integer;
begin
  Radius := Min(RadiusX, RadiusY);
  EdgeProfile(Radius, Profile);
  Inset := Profile.Offsets[2] - Radius;
  Outset := Profile.Offsets[3] - Radius;
  EllipseOutline(Point, RadiusX, RadiusY);
  C := LfsColorF(Color, Self.Opacity);
  glColor4f(C.R, C.G, C.B, Profile.Alphas[2] * Opacity * C.A);
  glBegin(GL_TRIANGLE_FAN);
  glVertex2f(Point.X, Point.Y);
  for i := 0 to High(EllipseNormals) do
    OffsetVertex(FCenters[i], EllipseNormals[i], Inset);
  glEnd;
  glBegin(GL_TRIANGLE_STRIP);
  for i := 0 to High(EllipseNormals) do
    BandSpan(FCenters[i], EllipseNormals[i], Inset, Outset, Profile.Alphas[2] * Opacity, Profile.Alphas[3] * Opacity, C);
  glEnd;
end;

procedure TLfsGLCanvas.StrokeEllipse(Point: TLfsPoint; RadiusX, RadiusY, PenSize: single; PenColor: TColor);
begin
  if PenSize <= 0 then exit;
  EllipseOutline(Point, RadiusX, RadiusY);
  EvenHalfWidths(PenHalf(PenSize), Length(EllipseNormals));
  FillRibbon(FCenters, EllipseNormals, FHalfWidths, Length(EllipseNormals), PenColor);
end;

procedure TLfsGLCanvas.RectangleVertices(Rect: TLfsRect);
begin
  glVertex2f(Rect.Left, Rect.Top);
  glVertex2f(Rect.Right, Rect.Top);
  glVertex2f(Rect.Right, Rect.Bottom);
  glVertex2f(Rect.Left, Rect.Bottom);
end;

procedure TLfsGLCanvas.FillRectangle(Rect: TLfsRect; Color: TColor);
begin
  SetColor(Color);
  glBegin(GL_QUADS);
  RectangleVertices(Rect);
  glEnd;
end;

procedure TLfsGLCanvas.StrokeRectangle(Rect: TLfsRect; PenSize: single; PenColor: TColor);
begin
  glLineWidth(PenSize);
  SetColor(PenColor);
  glBegin(GL_LINE_LOOP);
  RectangleVertices(Rect);
  glEnd;
end;

// Font must be selected into FDC
function TLfsGLCanvas.CreateFont(Font: TFont): TObject;
begin
  Result := TLfsGLFont.Create(FDC);
end;

function TLfsGLCanvas.MeasureText(const Text: WideString; Font: TFont): TLfsSize;
var
  OldFont: HGDIOBJ;
begin
  OldFont := SelectObject(FDC, Font.Handle);
  try
    FTextFont := TLfsGLFont(FontCache.Get(Font, CreateFont));
    Result := LfsSize(FTextFont.TextWidth(FDC, Text), FTextFont.Height); // builds missing glyphs
  finally
    SelectObject(FDC, OldFont);
  end;
end;

// Snapped text (static labels) is crisp, glyph texels 1:1 on pixels; unsnapped text
// (labels that follow moving points) keeps its fractional position and moves smoothly
function TLfsGLCanvas.TextOrigin(Point: TLfsPoint; PixelSnap: boolean): TLfsPoint;
begin
  if PixelSnap then
    Result := LfsPoint(Round(Point.X), Round(Point.Y))
  else
    Result := Point;
end;

procedure TLfsGLCanvas.RenderText(const Text: WideString; Origin: TLfsPoint; Font: TFont);
var
  Glyph: PLfsGLGlyph;
  PenX, Baseline, X0, Y0: Single;
  i: Integer;
  Bound: GLuint;
begin
  PenX := Origin.X;
  Baseline := Origin.Y + FTextFont.Ascent;
  SetColor(Font.Color);
  glEnable(GL_TEXTURE_2D);
  Bound := 0;
  for i := 1 to Length(Text) do
    begin
      Glyph := FTextFont.Glyph(FDC, Text[i]);
      if Glyph.Width > 0 then
        begin
          if Glyph.Texture <> Bound then
            begin
              if Bound <> 0 then glEnd;
              Bound := Glyph.Texture;
              glBindTexture(GL_TEXTURE_2D, Bound);
              glBegin(GL_QUADS);
            end;
          X0 := PenX + Glyph.Left;
          Y0 := Baseline - Glyph.Top;
          glTexCoord2f(Glyph.U0, Glyph.V0); glVertex2f(X0, Y0);
          glTexCoord2f(Glyph.U1, Glyph.V0); glVertex2f(X0 + Glyph.Width, Y0);
          glTexCoord2f(Glyph.U1, Glyph.V1); glVertex2f(X0 + Glyph.Width, Y0 + Glyph.Height);
          glTexCoord2f(Glyph.U0, Glyph.V1); glVertex2f(X0, Y0 + Glyph.Height);
        end;
      PenX := PenX + Glyph.Advance;
    end;
  if Bound <> 0 then glEnd;
  glDisable(GL_TEXTURE_2D);
end;

procedure TLfsGLCanvas.Clear(Color: TColor);
var
  C: TLfsColorF;
begin
  C := LfsColorF(Color);
  glClearColor(C.R, C.G, C.B, C.A);
  glClear(GL_COLOR_BUFFER_BIT);
end;

procedure TLfsGLCanvas.SetColor(Color: TColor);
var
  C: TLfsColorF;
begin
  C := LfsColorF(Color, Opacity);
  glColor4fv(@C);
end;

procedure TLfsGLCanvas.CleanupOpenGL;
begin
  FreeAndNil(FContext);
  FDC := 0;
end;

procedure TLfsGLCanvas.SetupViewport;
begin
  LfsGLPixelView(Control.ClientWidth, Control.ClientHeight);
end;

var
  i: Integer;
initialization
  for i := 0 to EllipseSegments - 1 do
    EllipseNormals[i] := LfsPoint(Cos(2 * PI * i / EllipseSegments), Sin(2 * PI * i / EllipseSegments));
  EllipseNormals[EllipseSegments] := EllipseNormals[0];
end.
