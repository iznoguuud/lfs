{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIDraw;

{$INCLUDE .\LfsDefines.inc}

// LFS's buttons drawn as LFS shows them, and the control with a picture of its screen (TLfsScreenControl):
// the background, and the text in LFS's own letters (LfsLetters), or in a similar font as wide as LFS draws it when
// the program has none.

interface

uses
  Windows, Messages, SysUtils, Classes, Types, Graphics, Controls, Forms, Math, LfsTypes, LfsUI, LfsUILayout, LfsUILetters;

type
  // The shape of the screen LFS runs on: 4:3, 16:10, 16:9, 21:9; arAuto: that of the control, which it fills
  TLfsUIAspectRatio = (ar4x3, ar16x10, ar16x9, ar21x9, arAuto);

  // Where a picture of the LFS screen is in a control, in pixels
  TLfsUIScreenPlace = record
    Screen: TRect;
    Origin: TPoint; // of unit 0, 0
    ScaleX, ScaleY: Double; // of a unit: LFS stretches its 200 over the screen's width and height
  end;

const
  // The scene behind the buttons in a picture of the screen
  LfsUIScreenColor = $00584A3E;
  // Width / height of each AspectRatio that has one of its own (LfsScreenRatio: of all)
  LfsUIAspectRatios: array[ar4x3..ar21x9] of Double = (4 / 3, 16 / 10, 16 / 9, 21 / 9);

type
  // A control with a picture of LFS's screen, the base of TLfsUIDesigner and TLfsScreenView: the largest screen of the
  // AspectRatio that fits, in the middle, in its colours and with a frame round it. What is on the screen is a
  // descendant's (DrawContent).
  // Ctrl+wheel zooms round the mouse, Ctrl+Plus / Ctrl+Minus zoom, Ctrl+0 fits the screen in the control again (Zoom);
  // a drag pans (PanButton tells with which button), and so do the wheel (Shift+wheel across) and the scroll bars
  // while zoomed in; the cursor is four arrows meanwhile.
  TLfsScreenControl = class(TLfsUILayoutControl)
  private
    FColors: array of TColor; // the colour properties, by their index
    FAspectRatio: TLfsUIAspectRatio;
    FScreenPadding: Integer;
    FPlace: TLfsUIScreenPlace;
    FZoom: Double; // 1: the screen fits the control
    FPan: TPoint; // pixels the screen is moved from the middle
    FPanning: boolean;
    FPanFrom: TPoint; // FPan and the mouse when a pan began
    FPanStart: TPoint;
    FPanCursor: TCursor; // the cursor before it
    FRoom: TPoint; // pixels the screen can pan each way
    FUpdatingView: boolean;
    FScene: TBitmap; // the screen with its content
    FSceneValid: boolean; // FScene shows it as it is (Invalidate: no longer)
    procedure SetAspectRatio(const Value: TLfsUIAspectRatio);
    procedure SetScreenPadding(const Value: Integer);
    procedure DrawScreen(Canvas: TCanvas);
    procedure UpdateView;
    procedure UpdateGround;
    procedure ZoomAt(Value: Double; const P: TPoint);
    procedure BringTo(const UX, UY: Double; const P: TPoint);
    procedure SetZoom(const Value: Double);
    procedure CMColorChanged(var Message: TMessage); message CM_COLORCHANGED;
    procedure WMHScroll(var Message: TWMHScroll); message WM_HSCROLL;
    procedure WMVScroll(var Message: TWMVScroll); message WM_VSCROLL;
  protected
    // The colour properties of a descendant: their defaults, by an index after those there are
    procedure AddColors(const Defaults: array of TColor);
    function GetColor(Index: Integer): TColor;
    procedure SetColor(Index: Integer; const Value: TColor);
    // What is on the screen, over its ground
    procedure DrawContent(Canvas: TCanvas); virtual; abstract;
    // The scene onto the window, with what is over it
    procedure PaintScene(Scene: TBitmap); virtual;
    // What is over the scene changed: painted again, the scene kept
    procedure InvalidateOverlay;
    // A drag with the button pans: the left and the middle one
    function PanButton(Button: TMouseButton): boolean; virtual;
    procedure StartPan(X, Y: Integer);
    procedure PanTo(X, Y: Integer);
    procedure Paint; override;
    procedure CreateWnd; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
    property Panning: boolean read FPanning;
    property Place: TLfsUIScreenPlace read FPlace;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Drawn again, the scene too
    procedure Invalidate; override;
    // The pixel rectangle of a rectangle of units
    function ToPixels(const R: TRect): TRect;
    // Zoomed in or out by a step round the middle; back to the screen fitting the control
    procedure ZoomIn;
    procedure ZoomOut;
    procedure ZoomToFit;
    // Zoomed so that a rectangle of units fills the control
    procedure ZoomToUnits(const R: TRect);
    // There is room to zoom in, to zoom out (zoomed in: not fitted)
    function CanZoomIn: boolean;
    function CanZoomOut: boolean;
    // 1: the screen fits the control; up to 8 times that
    property Zoom: Double read FZoom write SetZoom;
  published
    // The colour round the LFS screen
    property Color default clWindow;
    property ParentColor default false;
    property ScreenColor: TColor index 0 read GetColor write SetColor default LfsUIScreenColor;
    // The line round the LFS screen; clNone: none
    property ScreenBorderColor: TColor index 1 read GetColor write SetColor default clBlack;
    // The shape of the screen LFS runs on: the units are stretched to it as LFS stretches
    // them, the text is not. arAuto: the shape of the control, which it fills
    property AspectRatio: TLfsUIAspectRatio read FAspectRatio write SetAspectRatio default ar16x9;
    // Pixels left free round the LFS screen
    property ScreenPadding: Integer read FScreenPadding write SetScreenPadding default 0;
    property Align;
    property Anchors;
    property Constraints;
    property Enabled;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property TabOrder;
    property TabStop default true;
    property Visible;
    property OnEnter;
    property OnExit;
    property OnKeyDown;
  end;

const
  LfsUIPanCursor = crSizeAll; // as the race map's
// Width / height of an LFS screen of the Aspect in a control of Client pixels with Margin around it
function LfsScreenRatio(const Client: TPoint; Margin: Integer; Aspect: TLfsUIAspectRatio): Double;
// The height of the largest LFS screen of the Ratio that fits a control of Client pixels with Margin around it
function LfsFitScreenHeight(const Client: TPoint; Margin: Integer; const Ratio: Double): Double;
// An LFS screen of Height pixels in the middle of a control of Client pixels, moved by Pan
function LfsPlaceScreen(const Client: TPoint; const Height, Ratio: Double; const Pan: TPoint): TLfsUIScreenPlace;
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
procedure LfsDrawButtons(Bitmap: TBitmap; Aspect: TLfsUIAspectRatio; Buttons: TList); overload;
// The buttons alone, on the screen Place has
procedure LfsDrawButtons(Canvas: TCanvas; const Place: TLfsUIScreenPlace; Buttons: TList); overload;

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

  LeastScreen = 50; // pixels: a screen is not made smaller, however small its control is

function LfsScreenRatio(const Client: TPoint; Margin: Integer; Aspect: TLfsUIAspectRatio): Double;
begin
  if Aspect = arAuto then
    Result := Max(LeastScreen, Client.X - 2 * Margin) / Max(LeastScreen, Client.Y - 2 * Margin)
  else
    Result := LfsUIAspectRatios[Aspect];
end;

function LfsFitScreenHeight(const Client: TPoint; Margin: Integer; const Ratio: Double): Double;
begin
  Result := Max(LeastScreen, Min(Client.Y - 2 * Margin, (Client.X - 2 * Margin) / Ratio));
end;

function LfsPlaceScreen(const Client: TPoint; const Height, Ratio: Double; const Pan: TPoint): TLfsUIScreenPlace;
var
  Width, OffsetX: Double;
begin
  Width := Height * Ratio;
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

// How much wider (or narrower) than the font (selected in DC) draws it a character is drawn, for its ink to fill
// LFS's share of LFS's advance; Width: the LOGFONT width, Capital: the capital height in pixels.
// One whose ink is not measured is only narrowed, to stay within its advance
function LetterScale(DC: HDC; C: WideChar; Width: Integer; Capital: Double): Double;
var
  Ink: Double;
  Size: TSize;
begin
  Result := 1;
  if (Ord(C) < Low(TextInkPerWidth)) or (Ord(C) > High(TextInkPerWidth)) then
    begin
      if GetTextExtentPoint32W(DC, @C, 1, Size) and (Size.cx > 0) then
        Result := Min(1, LfsAdvance(C) * Capital / Size.cx);
      exit;
    end;
  Ink := TextInkPerWidth[Ord(C)] * Width;
  if Ink > 0 then Result := EnsureRange(LfsLetterFill * LfsAdvance(C) * Capital / Ink, 0.3, 3);
end;

// LFS text in its colours (Color where it has no colour code), capitals CapHeight pixels high,
// aligned in R and centred vertically on its capitals. Each letter goes where LFS puts it (its
// advances); it is LFS's own letter when the program has it (LfsLetters), else a letter of a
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
  OwnOnly: boolean; // LFS's own letters do for the whole text
begin
  Runs := LfsTextRuns(Text);
  if Runs = nil then exit;
  Letters := LfsLetters;
  CapHeight := Max(1, CapHeight);
  Total := 0;
  OwnOnly := true;
  for i := 0 to High(Runs) do
    for j := 1 to Length(Runs[i].Text) do
      begin
        Total := Total + LfsAdvance(Runs[i].Text[j]) * CapHeight;
        OwnOnly := OwnOnly and Letters.HasLetter(Runs[i].Text[j]);
      end;
  Squeeze := 1;
  if (Total > R.Right - R.Left) and (R.Right > R.Left) then Squeeze := (R.Right - R.Left) / Total;
  Font := 0;
  if not OwnOnly then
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
            if Letters.HasLetter(C) then
              Letters.DrawLetter(DC, C, X + Position, Y, CapHeight, Squeeze, RunColor)
            else
              begin
                Left := X + Round(Position);
                // Stretched about the letter's own origin
                Scale := LetterScale(DC, C, LogFont.lfWidth, CapHeight) * Squeeze;
                FillChar(Transform, SizeOf(Transform), 0);
                Transform.eM11 := Scale;
                Transform.eM22 := 1;
                Transform.eDx := Left * (1 - Scale);
                SetWorldTransform(DC, Transform);
                ExtTextOutW(DC, Left, Y, 0, nil, @C, 1, nil);
                // LFS's own letters are drawn without it
                ModifyWorldTransform(DC, Transform, MWT_IDENTITY);
              end;
            Position := Position + LfsAdvance(C) * CapHeight * Squeeze;
          end;
      end;
  finally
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
  // LFS keeps the insets on both sides whatever the alignment, and fits the text between. They go by the height: in a
  // button narrower than high half of the width at least stays for the text
  T := R;
  Padding := Min(Round((R.Bottom - R.Top) * TextPadding), (R.Right - R.Left) div 4);
  InflateRect(T, -Padding, 0);
  LfsDrawText(Canvas, Button.Text, T, Round((R.Bottom - R.Top) * LfsCapRatio(Button.Height)),
    LfsButtonColors[Button.Color], Button.Align);
end;

procedure LfsDrawButtons(Bitmap: TBitmap; Aspect: TLfsUIAspectRatio; Buttons: TList);
var
  Size: TPoint;
begin
  Size := Point(Bitmap.Width, Bitmap.Height);
  Bitmap.Canvas.Brush.Color := LfsUIScreenColor;
  Bitmap.Canvas.FillRect(Rect(0, 0, Size.X, Size.Y));
  LfsDrawButtons(Bitmap.Canvas, LfsPlaceScreen(Size, Size.Y, LfsScreenRatio(Size, 0, Aspect), Point(0, 0)), Buttons);
end;

procedure LfsDrawButtons(Canvas: TCanvas; const Place: TLfsUIScreenPlace; Buttons: TList);
var
  Button: TLfsButton;
  i: Integer;
begin
  for i := 0 to Buttons.Count - 1 do
    begin
      Button := Buttons[i];
      LfsDrawButton(Canvas, LfsUnitsToPixels(Place, Bounds(Button.Left, Button.Top, Button.Width, Button.Height)),
        Place.ScaleY, Button);
    end;
end;

{ TLfsScreenControl }

const
  MinZoom = 1;
  MaxZoom = 8;
  WheelPan = 40; // pixels a wheel notch pans

constructor TLfsScreenControl.Create(AOwner: TComponent);
begin
  inherited;
  TabStop := true;
  FScene := TBitmap.Create;
  // Drawn again when the letters change (a capture)
  LfsLetters.AddView(Self);
  FAspectRatio := ar16x9;
  FPlace.ScaleX := 2;
  FPlace.ScaleY := 2;
  FZoom := 1;
  AddColors([LfsUIScreenColor, clBlack]);
  Width := 320;
  Height := 200;
end;

destructor TLfsScreenControl.Destroy;
begin
  FScene.Free;
  inherited;
end;

procedure TLfsScreenControl.AddColors(const Defaults: array of TColor);
var
  i, First: Integer;
begin
  First := Length(FColors);
  SetLength(FColors, First + Length(Defaults));
  for i := 0 to High(Defaults) do
    FColors[First + i] := Defaults[i];
end;

function TLfsScreenControl.GetColor(Index: Integer): TColor;
begin
  Result := FColors[Index];
end;

procedure TLfsScreenControl.SetColor(Index: Integer; const Value: TColor);
begin
  if Value = FColors[Index] then exit;
  FColors[Index] := Value;
  UpdateGround;
  Invalidate;
end;

procedure TLfsScreenControl.SetAspectRatio(const Value: TLfsUIAspectRatio);
begin
  if Value = FAspectRatio then exit;
  FAspectRatio := Value;
  UpdateView;
end;

procedure TLfsScreenControl.SetScreenPadding(const Value: Integer);
begin
  if LfsChange(FScreenPadding, Max(0, Value)) then UpdateView;
end;

// A control loaded from a form file gets its size while loading, when the VCL skips Resize: the
// view is placed once the window exists
procedure TLfsScreenControl.CreateWnd;
begin
  inherited;
  UpdateView;
end;

procedure TLfsScreenControl.Resize;
begin
  inherited;
  UpdateView;
end;

// The largest screen of the aspect that fits, times Zoom, in the middle moved by the pan; the pan
// goes as far as the screen's edges (and the padding), and the scroll bars show it when it can
procedure TLfsScreenControl.UpdateView;
var
  Width, Height, Ratio: Double;
  Size: TPoint;
  i: Integer;
begin
  if FUpdatingView then exit;
  FUpdatingView := true;
  try
    // Scroll bars coming or going change the client: placed again for its new size
    for i := 1 to 3 do
      begin
        Size := Point(ClientWidth, ClientHeight);
        Ratio := LfsScreenRatio(Size, FScreenPadding, FAspectRatio);
        Height := LfsFitScreenHeight(Size, FScreenPadding, Ratio) * FZoom;
        Width := Height * Ratio;
        FRoom := Point(Max(0, Round(Width - ClientWidth) div 2 + FScreenPadding),
          Max(0, Round(Height - ClientHeight) div 2 + FScreenPadding));
        if FZoom = 1 then FRoom := Point(0, 0);
        FPan := Point(EnsureRange(FPan.X, -FRoom.X, FRoom.X), EnsureRange(FPan.Y, -FRoom.Y, FRoom.Y));
        FPlace := LfsPlaceScreen(Size, Height, Ratio, FPan);
        // Panned furthest right the bar is at its start
        LfsSetScrollBar(Self, SB_HORZ, 2 * FRoom.X + ClientWidth - 1, ClientWidth, FRoom.X - FPan.X);
        LfsSetScrollBar(Self, SB_VERT, 2 * FRoom.Y + ClientHeight - 1, ClientHeight, FRoom.Y - FPan.Y);
        if (Size.X = ClientWidth) and (Size.Y = ClientHeight) then break;
      end;
  finally
    FUpdatingView := false;
  end;
  UpdateGround;
  Invalidate;
end;

// The brush has the colour that is at the control's edges, the screen's where that covers all of it: a program's look
// goes on with it inside a frame, the control's own or its parent's, which are painted again
procedure TLfsScreenControl.UpdateGround;
var
  Ground: TColor;
begin
  Ground := Color;
  // The colours are not there yet while the ancestors are made
  if FColors <> nil then
    with FPlace.Screen do
      if (Left <= 0) and (Top <= 0) and (Right >= ClientWidth) and (Bottom >= ClientHeight) then Ground := ScreenColor;
  if Ground = Brush.Color then exit;
  Brush.Color := Ground;
  if not HandleAllocated then exit;
  Perform(WM_NCPAINT, 1, 0);
  if Parent <> nil then Parent.Perform(WM_NCPAINT, 1, 0);
end;

procedure TLfsScreenControl.CMColorChanged(var Message: TMessage);
begin
  inherited;
  UpdateGround;
end;

procedure TLfsScreenControl.WMHScroll(var Message: TWMHScroll);
begin
  FPan.X := FRoom.X - LfsScrollPosition(Self, SB_HORZ, Message.ScrollCode, FRoom.X - FPan.X, WheelPan, ClientWidth);
  UpdateView;
end;

procedure TLfsScreenControl.WMVScroll(var Message: TWMVScroll);
begin
  FPan.Y := FRoom.Y - LfsScrollPosition(Self, SB_VERT, Message.ScrollCode, FRoom.Y - FPan.Y, WheelPan, ClientHeight);
  UpdateView;
end;

function TLfsScreenControl.PanButton(Button: TMouseButton): boolean;
begin
  Result := Button in [mbLeft, mbMiddle];
end;

// A pan from the mouse at X, Y. Its cursor is set at once too: Cursor shows only when the mouse is
// not captured
procedure TLfsScreenControl.StartPan(X, Y: Integer);
begin
  FPanning := true;
  FPanStart := Point(X, Y);
  FPanFrom := FPan;
  FPanCursor := Cursor;
  Cursor := LfsUIPanCursor;
  Windows.SetCursor(Screen.Cursors[LfsUIPanCursor]);
end;

procedure TLfsScreenControl.PanTo(X, Y: Integer);
begin
  FPan := Point(FPanFrom.X + X - FPanStart.X, FPanFrom.Y + Y - FPanStart.Y);
  UpdateView;
end;

// Zoomed to Value with the point of the screen under P (a pixel) staying there
procedure TLfsScreenControl.ZoomAt(Value: Double; const P: TPoint);
var
  UX, UY: Double;
begin
  Value := EnsureRange(Value, MinZoom, MaxZoom);
  if Value = FZoom then exit;
  UX := (P.X - FPlace.Origin.X) / FPlace.ScaleX;
  UY := (P.Y - FPlace.Origin.Y) / FPlace.ScaleY;
  FZoom := Value;
  BringTo(UX, UY, P);
end;

// Panned until the unit UX, UY is under P (a pixel), as far as there is room
procedure TLfsScreenControl.BringTo(const UX, UY: Double; const P: TPoint);
begin
  UpdateView;
  Inc(FPan.X, Round(P.X - FPlace.Origin.X - UX * FPlace.ScaleX));
  Inc(FPan.Y, Round(P.Y - FPlace.Origin.Y - UY * FPlace.ScaleY));
  UpdateView;
end;

procedure TLfsScreenControl.ZoomToUnits(const R: TRect);
begin
  if IsRectEmpty(R) then exit;
  FZoom := EnsureRange(FZoom * Min(ClientWidth / ((R.Right - R.Left) * FPlace.ScaleX),
    ClientHeight / ((R.Bottom - R.Top) * FPlace.ScaleY)), MinZoom, MaxZoom);
  BringTo((R.Left + R.Right) / 2, (R.Top + R.Bottom) / 2, Point(ClientWidth div 2, ClientHeight div 2));
end;

procedure TLfsScreenControl.SetZoom(const Value: Double);
begin
  ZoomAt(Value, Point(ClientWidth div 2, ClientHeight div 2));
end;

procedure TLfsScreenControl.ZoomIn;
begin
  Zoom := FZoom * LfsZoomStep;
end;

procedure TLfsScreenControl.ZoomOut;
begin
  Zoom := FZoom / LfsZoomStep;
end;

function TLfsScreenControl.CanZoomIn: boolean;
begin
  Result := FZoom < MaxZoom;
end;

function TLfsScreenControl.CanZoomOut: boolean;
begin
  Result := FZoom > MinZoom;
end;

procedure TLfsScreenControl.ZoomToFit;
begin
  FZoom := 1;
  UpdateView;
end;

// Ctrl: zoomed round the mouse; zoomed in: panned, across with Shift
function TLfsScreenControl.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result then exit;
  if ssCtrl in Shift then
    ZoomAt(FZoom * Power(LfsZoomStep, WheelDelta / LfsWheelNotch), ScreenToClient(MousePos))
  else
    begin
      if ssShift in Shift then
        Inc(FPan.X, WheelDelta * WheelPan div LfsWheelNotch)
      else
        Inc(FPan.Y, WheelDelta * WheelPan div LfsWheelNotch);
      UpdateView;
    end;
  Result := true;
end;

// The size is rounded on its own, not as the difference of the rounded edges: an element keeps
// its pixel size (and its text the same height) wherever it is moved
function TLfsScreenControl.ToPixels(const R: TRect): TRect;
begin
  Result := LfsUnitsToPixels(FPlace, R);
end;

procedure TLfsScreenControl.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  // The second press of a double click comes after DblClick, which may have shown a dialog that
  // took the release: no drag from it, and the mouse let go
  if ssDouble in Shift then
    MouseCapture := false
  else if PanButton(Button) then
    StartPan(X, Y);
end;

procedure TLfsScreenControl.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if FPanning then PanTo(X, Y);
end;

procedure TLfsScreenControl.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if not FPanning then exit;
  FPanning := false;
  Cursor := FPanCursor;
end;

procedure TLfsScreenControl.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  case LfsZoomKey(Key, Shift) of
    zcIn: ZoomIn;
    zcOut: ZoomOut;
    zcFit: ZoomToFit;
  else
    exit;
  end;
  Key := 0;
end;

procedure TLfsScreenControl.DrawScreen(Canvas: TCanvas);
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  Canvas.Brush.Color := ScreenColor;
  Canvas.FillRect(FPlace.Screen);
  if ScreenBorderColor <> clNone then
    begin
      Canvas.Brush.Style := bsClear;
      Canvas.Pen.Color := ScreenBorderColor;
      Canvas.Rectangle(FPlace.Screen.Left - 1, FPlace.Screen.Top - 1, FPlace.Screen.Right + 1, FPlace.Screen.Bottom + 1);
    end;
end;

procedure TLfsScreenControl.Invalidate;
begin
  FSceneValid := false;
  inherited;
end;

procedure TLfsScreenControl.InvalidateOverlay;
begin
  inherited Invalidate;
end;

// The scene is drawn when it changed (Invalidate), what is over it each time
procedure TLfsScreenControl.Paint;
begin
  if (FScene.Width <> ClientWidth) or (FScene.Height <> ClientHeight) then
    begin
      FScene.Width := ClientWidth;
      FScene.Height := ClientHeight;
      FSceneValid := false;
    end;
  if not FSceneValid then
    begin
      DrawScreen(FScene.Canvas);
      DrawContent(FScene.Canvas);
      FSceneValid := true;
    end;
  PaintScene(FScene);
end;

procedure TLfsScreenControl.PaintScene(Scene: TBitmap);
begin
  Canvas.Draw(0, 0, Scene);
end;
initialization

finalization
  Dot.Free;
end.
