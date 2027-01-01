{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsGdiPlusCanvas;

{$INCLUDE .\LfsDefines.inc}

interface

uses
  Windows, Sysutils, Math, Controls, Graphics, Classes, Types, LfsTypes, LfsCanvas,
  LfsGdiP;

type
  // GDI+ font of the font cache
  TLfsGdiPlusFont = class(TObject)
  public
    Font: GpFont;
    constructor Create(Font: GpFont);
    destructor Destroy; override;
  end;

  // Draws into an off-screen surface (TLfsGPSurface) that EndPaint copies to the window
  TLfsGdiPlusCanvas = class(TLfsCanvas)
  private
    FPen: GpPen;
    FBrush: GpBrush;
    FGraphics: GpGraphics;
    FSurface: TLfsGPSurface;
    FOuter: TLfsGPSurface; // its own while FSurface is that of BeginKept
    FTextFormat: GpStringFormat;
    FTextFont: GpFont; // MeasureText: the font of the text
    FTextRect: TGPRectF; // MeasureText: the size of the text
    function NewSurface: TLfsGPSurface;
    function CreateFont(Font: TFont): TObject;
    procedure SetBrush(Color: TColor; Opacity: single = 1);
    procedure SetPen(PenSize: single; PenColor: TColor);
  protected
    procedure StrokeLine(StartPoint, EndPoint: TLfsPoint; PenSize: single; PenColor: TColor); override;
    procedure FillEllipse(Point: TLfsPoint; RadiusX, RadiusY: single; Color: TColor; Opacity: single); override;
    procedure StrokeEllipse(Point: TLfsPoint; RadiusX, RadiusY, PenSize: single; PenColor: TColor); override;
    procedure FillRectangle(Rect: TLfsRect; Color: TColor); override;
    procedure StrokeRectangle(Rect: TLfsRect; PenSize: single; PenColor: TColor); override;
    function MeasureText(const Text: WideString; Font: TFont): TLfsSize; override;
    function TextOrigin(Point: TLfsPoint; PixelSnap: boolean): TLfsPoint; override;
    procedure RenderText(const Text: WideString; Origin: TLfsPoint; Font: TFont); override;
    procedure DrawLines(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor); override;
  public
    constructor Create(Control: TCustomControl); override;
    destructor Destroy; override;
    procedure EnableSmoothing(Value: boolean);
    procedure BeginPaint(Canvas: TCanvas); override;
    procedure EndPaint(Canvas: TCanvas); override;
    procedure FillPolygon(const Points: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single = 1); override;
    procedure Clear(Color: TColor); override;
    // Of the whole canvas alone, painted all over: its pixels are copied
    function BeginKept(const Area: TLfsRect): boolean; override;
    function EndKept: TLfsKept; override;
    function DrawKept(Kept: TLfsKept): boolean; override;
  end;

implementation

type
  TKeptSurface = class(TLfsKept)
    Surface: TLfsGPSurface;
    Width, Height: Integer;
    destructor Destroy; override;
  end;

destructor TKeptSurface.Destroy;
begin
  Surface.Free;
  inherited;
end;

{ TLfsGdiPlusFont }

constructor TLfsGdiPlusFont.Create(Font: GpFont);
begin
  inherited Create;
  Self.Font := Font;
end;

destructor TLfsGdiPlusFont.Destroy;
begin
  if Font <> nil then GdipDeleteFont(Font);
  inherited;
end;

{ TLfsGdiPlusCanvas }

constructor TLfsGdiPlusCanvas.Create(Control: TCustomControl);
begin
  inherited;
  FSurface := NewSurface;
  GdipCreatePen1(0, 1, UnitWorld, FPen);
  GdipSetPenLineJoin(FPen, LineJoinRound); // smooth corners where lines meet
  GdipCreateSolidFill(0, FBrush);
  // Text is drawn in a rectangle of exactly its measured size
  FTextFormat := LfsGPCreateTextFormat;
end;

destructor TLfsGdiPlusCanvas.Destroy;
begin
  FSurface.Free;
  GdipDeletePen(FPen);
  GdipDeleteBrush(FBrush);
  GdipDeleteStringFormat(FTextFormat);
  inherited;
end;

function TLfsGdiPlusCanvas.NewSurface: TLfsGPSurface;
begin
  Result := TLfsGPSurface.Create(SmoothingModeHighQuality, TextRenderingHintAntiAlias);
end;

function TLfsGdiPlusCanvas.BeginKept(const Area: TLfsRect): boolean;
begin
  Result := (Area.Left <= 0) and (Area.Top <= 0) and (Area.Right >= Control.ClientWidth) and (Area.Bottom >= Control.ClientHeight);
  if not Result then exit;
  FOuter := FSurface;
  FSurface := NewSurface;
  FGraphics := FSurface.Graphics(Control.ClientWidth, Control.ClientHeight);
end;

function TLfsGdiPlusCanvas.EndKept: TLfsKept;
var
  Kept: TKeptSurface;
begin
  Kept := TKeptSurface.Create;
  Kept.Surface := FSurface;
  Kept.Width := Control.ClientWidth;
  Kept.Height := Control.ClientHeight;
  FSurface := FOuter;
  FOuter := nil;
  FGraphics := FSurface.Graphics(Control.ClientWidth, Control.ClientHeight);
  Result := Kept;
end;

function TLfsGdiPlusCanvas.DrawKept(Kept: TLfsKept): boolean;
var
  Mine: TKeptSurface absolute Kept;
begin
  Result := (Kept is TKeptSurface) and (Mine.Width = Control.ClientWidth) and (Mine.Height = Control.ClientHeight);
  if Result then FSurface.CopyFrom(Mine.Surface);
end;

procedure TLfsGdiPlusCanvas.EnableSmoothing(Value: boolean);
begin
  if (Value) then
    GdipSetSmoothingMode(FGraphics, SmoothingModeHighQuality)
  else
    GdipSetSmoothingMode(FGraphics, SmoothingModeNone);
end;

procedure TLfsGdiPlusCanvas.BeginPaint(Canvas: TCanvas);
begin
  FGraphics := FSurface.Graphics(Control.ClientWidth, Control.ClientHeight);
end;

procedure TLfsGdiPlusCanvas.EndPaint(Canvas: TCanvas);
begin
  FSurface.CopyTo(Canvas.Handle);
end;

procedure TLfsGdiPlusCanvas.SetPen(PenSize: single; PenColor: TColor);
begin
  GdipSetPenWidth(FPen, PenSize);
  GdipSetPenColor(FPen, LfsGPColor(PenColor, Self.Opacity));
end;

procedure TLfsGdiPlusCanvas.SetBrush(Color: TColor; Opacity: single = 1);
begin
  GdipSetSolidFillColor(FBrush, LfsGPColor(Color, Opacity * Self.Opacity));
end;

procedure TLfsGdiPlusCanvas.StrokeLine(StartPoint, EndPoint: TLfsPoint; PenSize: single; PenColor: TColor);
begin
  SetPen(PenSize, PenColor);
  GdipDrawLine(FGraphics, FPen, StartPoint.X, StartPoint.Y, EndPoint.X, EndPoint.Y);
end;

// TLfsPoint has the layout of a GDI+ point (two singles)
procedure TLfsGdiPlusCanvas.DrawLines(const Points: array of TLfsPoint; Count: Integer; PenSize: single; PenColor: TColor);
begin
  SetPen(PenSize, PenColor);
  GdipDrawLines(FGraphics, FPen, @Points[0], Count);
end;

procedure TLfsGdiPlusCanvas.FillPolygon(const Points: array of TLfsPoint; Count: Integer; Color: TColor; Opacity: Single);
begin
  if Count < 3 then exit;
  SetBrush(Color, Opacity);
  GdipFillPolygon(FGraphics, FBrush, @Points[0], Count, FillModeWinding);
end;

procedure TLfsGdiPlusCanvas.FillEllipse(Point: TLfsPoint; RadiusX, RadiusY: single; Color: TColor; Opacity: single);
begin
  SetBrush(Color, Opacity);
  GdipFillEllipse(FGraphics, FBrush, Point.X - RadiusX, Point.Y - RadiusY, RadiusX * 2, RadiusY * 2);
end;

procedure TLfsGdiPlusCanvas.StrokeEllipse(Point: TLfsPoint; RadiusX, RadiusY, PenSize: single; PenColor: TColor);
begin
  SetPen(PenSize, PenColor);
  GdipDrawEllipse(FGraphics, FPen, Point.X - RadiusX, Point.Y - RadiusY, RadiusX * 2, RadiusY * 2);
end;

procedure TLfsGdiPlusCanvas.FillRectangle(Rect: TLfsRect; Color: TColor);
begin
  SetBrush(Color);
  GdipFillRectangle(FGraphics, FBrush, Rect.Left, Rect.Top, Rect.Right - Rect.Left, Rect.Bottom - Rect.Top);
end;

procedure TLfsGdiPlusCanvas.StrokeRectangle(Rect: TLfsRect; PenSize: single; PenColor: TColor);
begin
  SetPen(PenSize, PenColor);
  GdipDrawRectangle(FGraphics, FPen, Rect.Left, Rect.Top, Rect.Right - Rect.Left, Rect.Bottom - Rect.Top);
end;

// A layout rectangle of no size: measured from its origin, unbounded
function TLfsGdiPlusCanvas.MeasureText(const Text: WideString; Font: TFont): TLfsSize;
var
  Origin: TGPRectF;
begin
  FTextFont := TLfsGdiPlusFont(FontCache.Get(Font, CreateFont)).Font;
  FillChar(Origin, SizeOf(Origin), 0);
  FillChar(FTextRect, SizeOf(FTextRect), 0);
  GdipMeasureString(FGraphics, PWideChar(Text), Length(Text), FTextFont, @Origin, FTextFormat, @FTextRect, nil, nil);
  Result := LfsSize(FTextRect.Width, FTextRect.Height);
end;

// The text and its background go half a pixel right and 0.6 pixels down of the aligned point
function TLfsGdiPlusCanvas.TextOrigin(Point: TLfsPoint; PixelSnap: boolean): TLfsPoint;
begin
  Result := LfsPoint(Point.X + 0.5, Point.Y + 0.6);
end;

procedure TLfsGdiPlusCanvas.RenderText(const Text: WideString; Origin: TLfsPoint; Font: TFont);
begin
  FTextRect.X := Origin.X;
  FTextRect.Y := Origin.Y;
  SetBrush(Font.Color);
  GdipDrawString(FGraphics, PWideChar(Text), Length(Text), FTextFont, @FTextRect, FTextFormat, FBrush);
end;

procedure TLfsGdiPlusCanvas.Clear(Color: TColor);
begin
  GdipGraphicsClear(FGraphics, LfsGPColor(Color));
end;

function TLfsGdiPlusCanvas.CreateFont(Font: TFont): TObject;
begin
  Result := TLfsGdiPlusFont.Create(LfsGPCreateFontOf(Font));
end;

end.
