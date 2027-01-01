{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsControls;

{$INCLUDE .\LfsDefines.inc}

// TLfsPanel: the base of the components that paint their whole window themselves (the race map, the radar, the
// 3D view, the timeline, the views of a layout). It is a panel for its BorderStyle alone, so that what handles a panel's
// border, a program's look too, handles theirs: sunken with Ctl3D; without it a line of one pixel as the theme has it
// round lists, not the VCL's black one. Its Color is a list's, not a panel's. A click gives it the focus.

interface

uses
  Windows, Messages, Classes, Graphics, Controls, Forms, ExtCtrls;

type
  TLfsPanel = class(TCustomPanel)
  private
    procedure WMEraseBkgnd(var Message: TMessage); message WM_ERASEBKGND;
    procedure WMNCPaint(var Message: TMessage); message WM_NCPAINT;
  protected
    function GetClientRect: TRect; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    property Color default clWindow;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property BorderStyle;
    property Ctl3D;
    property ParentCtl3D;
  end;

// A line that is only to be seen, not to stand out, such as one over many lines of text (clBtnShadow is stronger): halfway
// between clBtnFace and clBtnShadow
function LfsFaintLine: TColor;

// The line round Control (its window has WS_BORDER) as a list or a tree view has it, over the black one Windows draws: in
// the theme's colour, in clBtnShadow without themes; where clWindow is dark, in LfsFaintLine. For its WM_NCPAINT, after
// the inherited one, with the Region that message gives (0 or 1: all of it)
procedure LfsPaintFrame(Control: TWinControl; Region: HRGN = 0);

implementation

uses
  Themes, UxTheme, LfsTypes;

constructor TLfsPanel.Create(AOwner: TComponent);
begin
  inherited;
  // It holds no controls of a form, has no text of its name, and nothing of its parent shows through
  ControlStyle := ControlStyle - [csAcceptsControls, csSetCaption];
  ParentBackground := false;
  Color := clWindow;
  BevelOuter := bvNone;
  FullRepaint := false;
end;

// Without a window (the VCL would make one, which needs a parent) the size without a border
function TLfsPanel.GetClientRect: TRect;
begin
  if HandleAllocated then Result := inherited GetClientRect else Result := Rect(0, 0, Width, Height);
end;

// What it shows is as large as it is
procedure TLfsPanel.Resize;
begin
  inherited;
  Invalidate;
end;

// For its keys and the mouse wheel, which goes to the focused control. A control inside that has the focus keeps it
procedure TLfsPanel.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if CanFocus and not ContainsControl(FindControl(GetFocus)) then SetFocus;
end;

procedure TLfsPanel.WMEraseBkgnd(var Message: TMessage);
begin
  Message.Result := 1;
end;

procedure TLfsPanel.WMNCPaint(var Message: TMessage);
begin
  inherited;
  if (BorderStyle = bsSingle) and not Ctl3D then LfsPaintFrame(Self, HRGN(Message.WParam));
end;

function LfsFaintLine: TColor;
begin
  Result := LfsBlendColor(clBtnFace, clBtnShadow, 0.5);
end;

procedure LfsPaintFrame(Control: TWinControl; Region: HRGN);
var
  Theme: HTHEME;
  Color: COLORREF;
  DC: HDC;
  R: TRect;
  Brush: HBRUSH;
  Clip: HRGN;
begin
  if ThemeServices.ThemesEnabled then Theme := OpenThemeData(Control.Handle, 'TreeView') else Theme := 0;
  if (Theme = 0) or (GetThemeColor(Theme, 0, 0, TMT_BORDERCOLOR, Color) <> S_OK) then
    Color := ColorToRGB(clBtnShadow);
  if LfsIsDark(clWindow) then Color := LfsFaintLine;
  if Theme <> 0 then CloseThemeData(Theme);
  DC := GetWindowDC(Control.Handle);
  Brush := CreateSolidBrush(Color);
  try
    GetWindowRect(Control.Handle, R);
    if Region > 1 then
      begin
        // given in the screen's coordinates
        Clip := CreateRectRgn(0, 0, 0, 0);
        CombineRgn(Clip, Region, 0, RGN_COPY);
        OffsetRgn(Clip, -R.Left, -R.Top);
        SelectClipRgn(DC, Clip);
        DeleteObject(Clip);
      end;
    OffsetRect(R, -R.Left, -R.Top);
    FrameRect(DC, R, Brush);
  finally
    DeleteObject(Brush);
    ReleaseDC(Control.Handle, DC);
  end;
end;

end.
