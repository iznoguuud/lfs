{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsOverlay;

{$INCLUDE .\LfsDefines.inc}

// A see-through window over the picture of the LFS that runs on this computer, drawn on with Direct2D: it follows LFS's
// window, lies right above it (a window over LFS covers it too), lets the mouse through and never takes the focus. LFS
// has to run in a window or borderless.

interface

uses
  Windows, Messages, Classes, Types, Controls, LfsTypes, LfsClock, LfsD2D, LfsD2DCanvas;

type
  // Canvas is as large as LFS's picture, Width x Height pixels, and empty
  TLfsOverlayEvent = procedure(Canvas: TLfsD2DCanvas; Width, Height: Integer) of object;

  TLfsOverlay = class(TCustomControl)
  private
    FCanvas: TLfsD2DCanvas;
    FTimer: TLfsTimer;
    FFrames: TLfsFrameTimer; // while it Moves, and a little longer
    FMoves: boolean;
    FMoved: Double; // LfsSeconds of the last frame that did
    FChanged: boolean;
    FShown: boolean;
    FAllowed: boolean;
    FHidden: boolean;
    FEmpty: boolean;
    FTakesMouse: boolean;
    FOnDraw: TLfsOverlayEvent;
    procedure Tick(Sender: TObject);
    procedure Frame(Sender: TObject);
    procedure Draw;
    procedure SetMoves(const Value: boolean);
    procedure SetActive(const Value: boolean);
    function GetActive: boolean;
    procedure SetTakesMouse(const Value: boolean);
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMMouseActivate(var Message: TWMMouseActivate); message WM_MOUSEACTIVATE;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Whether this Windows can do it (Windows 7 and later)
    class function Available: boolean;
    // OnDraw is called again, soon: many changes at once are drawn once
    procedure Changed;
    // What is drawn moves by itself: OnDraw is called for each frame, about 60 a second
    property Moves: boolean read FMoves write SetMoves;
    // The time to draw at, in LfsClockTicks: the frame's while it Moves, which are evenly apart
    function FrameTime: Double;
    // It looks for LFS and lies over it; false at first
    property Active: boolean read GetActive write SetActive;
    // LFS shows what programs draw now, so it is to be seen; false at first
    property Allowed: boolean read FAllowed write FAllowed;
    // The user wants to see nothing of what programs draw
    property Hidden: boolean read FHidden write FHidden;
    // There is nothing to draw now: it is not seen until there is
    property Empty: boolean read FEmpty write FEmpty;
    // The mouse is this window's, over all of LFS's picture, instead of going through; the focus stays where it is
    property TakesMouse: boolean read FTakesMouse write SetTakesMouse;
    property OnDraw: TLfsOverlayEvent read FOnDraw write FOnDraw;
  end;

implementation

uses
  SysUtils, Graphics, LfsConfig;

const
  TickTime = 15; // ms: a picture for each of a 60 Hz screen's
  RetryTime = 1000; // ... after Direct2D failed
  FrameRate = 60;
  Rest = 1; // seconds without a move until the frames end: one often follows another
  // Not in Delphi 7's Windows unit
  WS_EX_LAYERED = $80000;
  WS_EX_NOACTIVATE = $8000000;
  LWA_ALPHA = 2;

type
  // Its target has an alpha, and pixels for units whatever Windows' scale is
  TOverlayCanvas = class(TLfsD2DCanvas)
  protected
    class function TargetProperties: TD2D1RenderTargetProperties; override;
  end;

  TMargins = array[0..3] of Integer;

  TExtendFrame = function(Wnd: HWND; const Margins: TMargins): HResult; stdcall;
  TSetAttributes = function(Wnd: HWND; Key: COLORREF; Alpha: Byte; Flags: DWORD): BOOL; stdcall;

var
  ExtendFrame: TExtendFrame = nil;
  SetAttributes: TSetAttributes = nil;

class function TOverlayCanvas.TargetProperties: TD2D1RenderTargetProperties;
begin
  Result := LfsD2DPixelTarget;
end;

{ TLfsOverlay }

class function TLfsOverlay.Available: boolean;
begin
  if not Assigned(ExtendFrame) then
    begin
      @ExtendFrame := LfsDllFunction('dwmapi.dll', 'DwmExtendFrameIntoClientArea');
      @SetAttributes := LfsDllFunction(user32, 'SetLayeredWindowAttributes');
    end;
  Result := Assigned(ExtendFrame) and Assigned(SetAttributes) and LfsD2DAvailable;
end;

constructor TLfsOverlay.Create(AOwner: TComponent);
begin
  inherited;
  SetBounds(0, 0, 1, 1);
  FTimer := TLfsTimer.Create(Self);
  FTimer.Enabled := false;
  FTimer.Interval := TickTime;
  FTimer.OnTimer := Tick;
  FFrames := TLfsFrameTimer.Create(Frame);
end;

destructor TLfsOverlay.Destroy;
begin
  FreeAndNil(FFrames);
  FreeAndNil(FCanvas);
  inherited;
end;

procedure TLfsOverlay.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := WS_POPUP;
  Params.ExStyle := WS_EX_LAYERED or WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW;
  if not FTakesMouse then Params.ExStyle := Params.ExStyle or WS_EX_TRANSPARENT;
  Params.WndParent := 0;
end;

// The frame of the whole window is glass: what Direct2D leaves out is see-through
procedure TLfsOverlay.CreateWnd;
const
  Whole: TMargins = (-1, -1, -1, -1);
begin
  inherited;
  SetAttributes(Handle, 0, 255, LWA_ALPHA);
  ExtendFrame(Handle, Whole);
end;

procedure TLfsOverlay.DestroyWnd;
begin
  FreeAndNil(FCanvas);
  FShown := false;
  inherited;
end;

procedure TLfsOverlay.Paint;
begin
  FChanged := true;
end;

procedure TLfsOverlay.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure TLfsOverlay.WMMouseActivate(var Message: TWMMouseActivate);
begin
  Message.Result := MA_NOACTIVATE;
end;

procedure TLfsOverlay.SetTakesMouse(const Value: boolean);
var
  Style: Integer;
begin
  if Value = FTakesMouse then exit;
  FTakesMouse := Value;
  FChanged := true;
  if not HandleAllocated then exit;
  Style := GetWindowLong(Handle, GWL_EXSTYLE);
  if Value then Style := Style and not WS_EX_TRANSPARENT else Style := Style or WS_EX_TRANSPARENT;
  SetWindowLong(Handle, GWL_EXSTYLE, Style);
end;

procedure TLfsOverlay.Changed;
begin
  FChanged := true;
end;

function TLfsOverlay.GetActive: boolean;
begin
  Result := FTimer.Enabled;
end;

procedure TLfsOverlay.SetActive(const Value: boolean);
begin
  if Value = FTimer.Enabled then exit;
  FTimer.Enabled := Value;
  if not Value then Moves := false;
  if not Value then FFrames.FrameRate := 0;
  FChanged := true;
  if not Value then DestroyHandle;
end;

// Where LFS's picture is on the screen; false while there is none to see
function LfsPicture(Lfs: HWND; out R: TRect): boolean;
var
  Corner: TPoint;
begin
  Result := (Lfs <> 0) and IsWindowVisible(Lfs) and not IsIconic(Lfs) and Windows.GetClientRect(Lfs, R) and
    (R.Right > 0) and (R.Bottom > 0);
  if not Result then exit;
  Corner := Point(0, 0);
  Windows.ClientToScreen(Lfs, Corner);
  OffsetRect(R, Corner.X, Corner.Y);
end;

// Wnd right above Lfs, under what lies over that
procedure PlaceAbove(Wnd, Lfs: HWND);
var
  Above: HWND;
begin
  Above := GetWindow(Lfs, GW_HWNDPREV);
  while (Above <> 0) and (Above <> Wnd) and not IsWindowVisible(Above) do
    Above := GetWindow(Above, GW_HWNDPREV);
  if Above = Wnd then exit;
  if Above = 0 then Above := HWND_TOP;
  SetWindowPos(Wnd, Above, 0, 0, 0, 0, SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
end;

procedure TLfsOverlay.Tick(Sender: TObject);
var
  Lfs: HWND;
  R: TRect;
  Seen: boolean;
begin
  Lfs := LfsWindow;
  Seen := FAllowed and not FHidden and not FEmpty and LfsPicture(Lfs, R);
  if Seen <> FShown then
    begin
      if Seen then ShowWindow(Handle, SW_SHOWNOACTIVATE) else ShowWindow(Handle, SW_HIDE);
      FShown := Seen;
      FChanged := true;
    end;
  if not Seen then exit;
  if (R.Right - R.Left <> Width) or (R.Bottom - R.Top <> Height) then
    begin
      SetBounds(R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top);
      if Assigned(FCanvas) then FCanvas.Resize;
      FChanged := true;
    end
  else if (R.Left <> Left) or (R.Top <> Top) then
    SetBounds(R.Left, R.Top, Width, Height);
  PlaceAbove(Handle, Lfs);
  if FChanged and (FFrames.FrameRate = 0) then Draw;
end;

procedure TLfsOverlay.SetMoves(const Value: boolean);
begin
  FMoves := Value;
  if not Value then exit;
  FMoved := LfsSeconds;
  FFrames.FrameRate := FrameRate;
end;

function TLfsOverlay.FrameTime: Double;
begin
  Result := FFrames.Time * 1000;
end;

procedure TLfsOverlay.Frame(Sender: TObject);
begin
  if FShown and (FMoves or FChanged) then Draw
  else if LfsSeconds - FMoved > Rest then FFrames.FrameRate := 0;
end;

procedure TLfsOverlay.Draw;
begin
  if FCanvas = nil then FCanvas := TOverlayCanvas.Create(Self);
  if not FCanvas.Lost then
    begin
      FChanged := false;
      FCanvas.BeginPaint(nil);
      try
        FCanvas.Clear(clNone);
        if Assigned(FOnDraw) then FOnDraw(FCanvas, Width, Height);
      finally
        FCanvas.EndPaint(nil);
      end;
    end;
  // Another one is made at the next tick
  FTimer.Interval := iif(FCanvas.Lost, RetryTime, TickTime);
  if not FCanvas.Lost then exit;
  FreeAndNil(FCanvas);
  FChanged := true;
end;

end.
