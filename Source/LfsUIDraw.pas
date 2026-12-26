unit LfsUIDraw;

{$INCLUDE .\LfsDefines.inc}

// LFS's buttons drawn as LFS shows them, for a control with a picture of its screen (TLfsUIDesigner):
// the background, and the text in LFS's own letters (LfsLetters), or in a similar font as wide as LFS draws it when
// the program has none.

interface

uses
  Windows, SysUtils, Classes, Types, Graphics, Forms, Math, LfsTypes, LfsUI, LfsUILayout, LfsUILetters;

type
  // The shape of the screen LFS runs on: 4:3, 16:10, 16:9, 21:9
  TLfsUIAspectRatio = (ar4x3, ar16x10, ar16x9, ar21x9);

  // Where a picture of the LFS screen is in a control, in pixels
  TLfsUIScreenPlace = record
    Screen: TRect;
    Origin: TPoint; // of unit 0, 0
    ScaleX, ScaleY: Double; // of a unit: LFS stretches its 200 over the screen's width and height
  end;

const
  // The scene behind the buttons in a picture of the screen
  LfsUIScreenColor = $00584A3E;
  // The colours of the text colour codes ^0 .. ^7
  LfsTextColors: array[0..7] of TColor = ($00000000, $000000FF, $0000FF00, $0000FFFF,
    $00FF0000, $00FF00FF, $00FFFF00, $00FFFFFF);
  // Width / height of each AspectRatio
  LfsUIAspectRatios: array[TLfsUIAspectRatio] of Double = (4 / 3, 16 / 10, 16 / 9, 21 / 9);

// The height of the largest LFS screen that fits a control of Client pixels with Margin around it
function LfsFitScreenHeight(const Client: TPoint; Margin: Integer; Aspect: TLfsUIAspectRatio): Double;
// An LFS screen of Height pixels in the middle of a control of Client pixels, moved by Pan
function LfsPlaceScreen(const Client: TPoint; Height: Double; Aspect: TLfsUIAspectRatio;
  const Pan: TPoint): TLfsUIScreenPlace;
// The pixels of a rectangle of units
function LfsUnitsToPixels(const Place: TLfsUIScreenPlace; const R: TRect): TRect;

// Color at the opacity Alpha over R
procedure LfsFillAlpha(Canvas: TCanvas; const R: TRect; Color: TColor; Alpha: Byte);
// The capital height of LFS text in the height of a button of Height units
function LfsCapRatio(Height: Integer): Double;
// LFS text in its colours (Color where it has no colour code), capitals CapHeight pixels high, aligned in R
procedure LfsDrawText(Canvas: TCanvas; const Text: string; R: TRect; CapHeight: Integer; Color: TColor;
  Align: TLfsButtonAlign);
// The button in R, its rectangle in pixels, ScaleY pixels a unit down: its background (none when it is transparent)
// and its text
procedure LfsDrawButton(Canvas: TCanvas; const R: TRect; ScaleY: Double; Button: TLfsButton);
// A whole LFS screen as large as Bitmap, with Buttons (TLfsButton), a later one over an earlier
procedure LfsDrawButtons(Bitmap: TBitmap; Aspect: TLfsUIAspectRatio; Buttons: TList);

implementation

const
  // The text of LFS, measured on its screen, in shares of the button height: capitals 0.47 high
  // from 12 units up, 0.57 to 0.60 in lower buttons (LfsCapRatio); 0.30 in from both sides to the
  // ink, 0.26 to where the first letter starts; text wider than that is narrowed, not lowered
  TextPadding = 0.26;
  // LFS's letters fill 85% of their advance on average (capitals 0.84, small letters 0.82,
  // digits 0.89): each letter drawn is scaled to that share of LFS's advance for it
  LfsLetterFill = 0.85;
  // LFS draws a button's background this far (in units of the screen's height) in from each of
  // its sides, so buttons that touch show a thin line between them (measured on its screen:
  // 0.75 - 1 pixel at 3.7 pixels a unit, across and down)
  BackgroundInset = 0.22;

function LfsFitScreenHeight(const Client: TPoint; Margin: Integer; Aspect: TLfsUIAspectRatio): Double;
const
  Least = 50;
begin
  Result := Max(Least, Min(Client.Y - 2 * Margin, (Client.X - 2 * Margin) / LfsUIAspectRatios[Aspect]));
end;

function LfsPlaceScreen(const Client: TPoint; Height: Double; Aspect: TLfsUIAspectRatio;
  const Pan: TPoint): TLfsUIScreenPlace;
var
  Width, OffsetX: Double;
begin
  Width := Height * LfsUIAspectRatios[Aspect];
  Result.Screen := Bounds(Round((Client.X - Width) / 2) + Pan.X, Round((Client.Y - Height) / 2) + Pan.Y, Round(Width),
    Round(Height));
  LfsUIScreenScale(Width, Height, Result.ScaleX, Result.ScaleY, OffsetX);
  Result.Origin := Point(Result.Screen.Left + Round(OffsetX), Result.Screen.Top);
end;

function LfsUnitsToPixels(const Place: TLfsUIScreenPlace; const R: TRect): TRect;
begin
  Result.Left := Place.Origin.X + Round(R.Left * Place.ScaleX);
  Result.Top := Place.Origin.Y + Round(R.Top * Place.ScaleY);
  Result.Right := Result.Left + Round((R.Right - R.Left) * Place.ScaleX);
  Result.Bottom := Result.Top + Round((R.Bottom - R.Top) * Place.ScaleY);
end;

var
  Dot: TBitmap; // one pixel of the colour AlphaBlend spreads over a rectangle, made at the first use

procedure LfsFillAlpha(Canvas: TCanvas; const R: TRect; Color: TColor; Alpha: Byte);
begin
  if Dot = nil then
    begin
      Dot := TBitmap.Create;
      Dot.PixelFormat := pf24bit;
      Dot.Width := 1;
      Dot.Height := 1;
    end;
  Dot.Canvas.Pixels[0, 0] := Color;
  LfsAlphaBlend(Canvas.Handle, R, Dot.Canvas.Handle, 1, 1, Alpha, false);
end;

// The capital height of LFS text in the height of a button of Height units
function LfsCapRatio(Height: Integer): Double;
begin
  if Height <= 4 then
    Result := 0.60
  else if Height <= 8 then
    Result := 0.60 - (Height - 4) * 0.0075
  else if Height < 12 then
    Result := 0.57 - (Height - 8) * 0.025
  else
    Result := 0.47;
end;

var
  TextFace: string = ''; // the font LFS text is drawn in, set up on first use
  TextWeight: Integer;
  TextCapRatio: Double; // its capital height in its font height
  TextInkPerWidth: array[LfsFirstChar..LfsLastChar] of Double; // ink of each character in pixels for each unit of
                                             // LOGFONT width, 0 for none

// The text font, Height pixels high (capitals and accents), Width units wide
function TextLogFont(Height, Width: Integer): TLogFont;
begin
  FillChar(Result, SizeOf(Result), 0);
  Result.lfHeight := -Height;
  Result.lfWidth := Width;
  Result.lfWeight := TextWeight;
  Result.lfQuality := ANTIALIASED_QUALITY;
  StrPLCopy(Result.lfFaceName, TextFace, High(Result.lfFaceName));
end;

// A DIN-like font (Bahnschrift, Windows 10 and later) when there is one, else bold Arial, and
// its proportions
procedure SetupTextFont;
const
  Size = 1000;
  Width = 400;
var
  DC: HDC;
  Font, Old: HFONT;
  LogFont: TLogFont;
  Glyph: TGlyphMetrics;
  Identity: TMat2;
  C: Integer;
begin
  if TextFace <> '' then exit;
  if Screen.Fonts.IndexOf('Bahnschrift SemiBold') >= 0 then
    begin
      TextFace := 'Bahnschrift SemiBold';
      TextWeight := FW_NORMAL;
    end
  else
    begin
      TextFace := 'Arial';
      TextWeight := FW_BOLD;
    end;
  // A set width: the ink of the H follows it in proportion, whatever the height
  LogFont := TextLogFont(Size, Width);
  DC := CreateCompatibleDC(0);
  Font := CreateFontIndirect(LogFont);
  Old := SelectObject(DC, Font);
  try
    FillChar(Identity, SizeOf(Identity), 0);
    Identity.eM11.value := 1;
    Identity.eM22.value := 1;
    GetGlyphOutlineW(DC, Ord('H'), GGO_METRICS, Glyph, 0, nil, Identity);
    TextCapRatio := Max(1, Glyph.gmBlackBoxY) / Size;
    for C := Low(TextInkPerWidth) to High(TextInkPerWidth) do
      begin
        FillChar(Glyph, SizeOf(Glyph), 0);
        if (C = 32) or (GetGlyphOutlineW(DC, C, GGO_METRICS, Glyph, 0, nil, Identity) = GDI_ERROR) then
          TextInkPerWidth[C] := 0
        else
          TextInkPerWidth[C] := Glyph.gmBlackBoxX / Width;
      end;
  finally
    SelectObject(DC, Old);
    DeleteObject(Font);
    DeleteDC(DC);
  end;
end;

// How much wider (or narrower) than the font draws it a character is drawn, for its ink to fill
// LFS's share of LFS's advance; Width: the LOGFONT width, Capital: the capital height in pixels
function LetterScale(C: WideChar; Width: Integer; Capital: Double): Double;
var
  Ink: Double;
begin
  Result := 1;
  if (Ord(C) < Low(TextInkPerWidth)) or (Ord(C) > High(TextInkPerWidth)) then exit;
  Ink := TextInkPerWidth[Ord(C)] * Width;
  if Ink > 0 then Result := EnsureRange(LfsLetterFill * LfsAdvance(C) * Capital / Ink, 0.3, 3);
end;

// LFS text in its colours (Color where it has no colour code), capitals CapHeight pixels high,
// aligned in R and centred vertically on its capitals. Each letter goes where LFS puts it (its
// advances); it is LFS's own letter when the program has them (LfsLetters), else a letter of a
// similar font as wide as LFS draws it. Text wider than R is narrowed to fit it, as LFS does.
procedure LfsDrawText(Canvas: TCanvas; const Text: string; R: TRect; CapHeight: Integer; Color: TColor;
  Align: TLfsButtonAlign);
var
  DC: HDC;
  Runs: TLfsTextRuns;
  LogFont: TLogFont;
  Font, Old: HFONT;
  Clip: HRGN;
  Transform: TXForm;
  Total, Squeeze, Position, Scale: Double;
  i, j, X, Y, Left: Integer;
  C: WideChar;
  Letters: TLfsUILetters;
  RunColor: TColor;
begin
  Runs := LfsTextRuns(Text);
  if Runs = nil then exit;
  // LFS's own letters when the program has them
  Letters := LfsLetters;
  if not Letters.Ready then Letters := nil;
  CapHeight := Max(1, CapHeight);
  Total := 0;
  for i := 0 to High(Runs) do
    for j := 1 to Length(Runs[i].Text) do
      Total := Total + LfsAdvance(Runs[i].Text[j]) * CapHeight;
  Squeeze := 1;
  if (Total > R.Right - R.Left) and (R.Right > R.Left) then Squeeze := (R.Right - R.Left) / Total;
  Font := 0;
  if Letters = nil then
    begin
      SetupTextFont;
      // The width that gives the H its LFS width; each letter is then scaled to its own
      LogFont := TextLogFont(Max(1, Round(CapHeight / TextCapRatio)),
        Max(1, Round(LfsLetterFill * LfsAdvance('H') * CapHeight / Max(0.01, TextInkPerWidth[Ord('H')]))));
      Font := CreateFontIndirect(LogFont);
    end;
  DC := Canvas.Handle;
  SaveDC(DC);
  if Font <> 0 then Old := SelectObject(DC, Font) else Old := 0;
  try
    // A clip in device pixels: the world transform does not move it
    Clip := CreateRectRgnIndirect(R);
    ExtSelectClipRgn(DC, Clip, RGN_AND);
    DeleteObject(Clip);
    case Align of
      baLeft: X := R.Left;
      baRight: X := R.Right - Round(Total * Squeeze);
    else
      X := (R.Left + R.Right - Round(Total * Squeeze)) div 2;
    end;
    // The baseline: the capitals centred
    Y := (R.Top + R.Bottom + CapHeight) div 2;
    SetTextAlign(DC, TA_LEFT or TA_BASELINE);
    SetBkMode(DC, TRANSPARENT);
    SetGraphicsMode(DC, GM_ADVANCED);
    Position := 0;
    for i := 0 to High(Runs) do
      begin
        if Runs[i].Color < 0 then RunColor := Color else RunColor := LfsTextColors[Runs[i].Color];
        SetTextColor(DC, ColorToRGB(RunColor));
        for j := 1 to Length(Runs[i].Text) do
          begin
            C := Runs[i].Text[j];
            if Assigned(Letters) then
              Letters.DrawLetter(DC, C, X + Position, Y, CapHeight, Squeeze, RunColor)
            else
              begin
                Left := X + Round(Position);
                // Stretched about the letter's own origin
                Scale := LetterScale(C, LogFont.lfWidth, CapHeight) * Squeeze;
                FillChar(Transform, SizeOf(Transform), 0);
                Transform.eM11 := Scale;
                Transform.eM22 := 1;
                Transform.eDx := Left * (1 - Scale);
                SetWorldTransform(DC, Transform);
                ExtTextOutW(DC, Left, Y, 0, nil, @C, 1, nil);
              end;
            Position := Position + LfsAdvance(C) * CapHeight * Squeeze;
          end;
      end;
  finally
    ModifyWorldTransform(DC, Transform, MWT_IDENTITY);
    if Font <> 0 then
      begin
        SelectObject(DC, Old);
        DeleteObject(Font);
      end;
    RestoreDC(DC, -1);
  end;
end;

procedure LfsDrawButton(Canvas: TCanvas; const R: TRect; ScaleY: Double; Button: TLfsButton);
var
  T: TRect;
  Back: TLfsUIBackground;
  Padding, Inset: Integer;
begin
  Back := LfsUIBackgroundOf(Button);
  if Back <> bgTransparent then
    begin
      // The background in from the sides, as LFS draws it (at least a pixel); the text is
      // placed in the whole button
      T := R;
      Inset := Max(1, Round(BackgroundInset * ScaleY));
      InflateRect(T, -Inset, -Inset);
      if (T.Right > T.Left) and (T.Bottom > T.Top) then
        LfsFillAlpha(Canvas, T, LfsUIBackgroundColors[Back], LfsUIBackgroundAlpha[Back]);
    end;
  if Button.Text = '' then exit;
  // LFS keeps the insets on both sides whatever the alignment, and fits the text between
  T := R;
  Padding := Round((R.Bottom - R.Top) * TextPadding);
  InflateRect(T, -Padding, 0);
  LfsDrawText(Canvas, Button.Text, T, Round((R.Bottom - R.Top) * LfsCapRatio(Button.Height)),
    LfsButtonColors[Button.Color], Button.Align);
end;

procedure LfsDrawButtons(Bitmap: TBitmap; Aspect: TLfsUIAspectRatio; Buttons: TList);
var
  Place: TLfsUIScreenPlace;
  Button: TLfsButton;
  i: Integer;
begin
  Place := LfsPlaceScreen(Point(Bitmap.Width, Bitmap.Height), Bitmap.Height, Aspect, Point(0, 0));
  Bitmap.Canvas.Brush.Color := LfsUIScreenColor;
  Bitmap.Canvas.FillRect(Rect(0, 0, Bitmap.Width, Bitmap.Height));
  for i := 0 to Buttons.Count - 1 do
    begin
      Button := Buttons[i];
      LfsDrawButton(Bitmap.Canvas, LfsUnitsToPixels(Place, Bounds(Button.Left, Button.Top, Button.Width, Button.Height)),
        Place.ScaleY, Button);
    end;
end;

initialization

finalization
  Dot.Free;
end.
