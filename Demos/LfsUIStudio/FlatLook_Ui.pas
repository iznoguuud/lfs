unit FlatLook_Ui;

// Visual Studio's flat look over a form's existing menus, bars and lists. A form gets it by itself, just before its
// OnCreate, when its unit names this one after Forms in its interface uses: its class then descends from the TForm
// here, as do the forms descending from it.
// - Menus: every TMenu of the form owner-drawn, the form's window procedure hooked (its menu bar) and the VCL's
//   PopupList (every popup menu). White ground, a column for the images (a checked item's on an accent box,
//   Windows' check mark without one), a square accent box under the mouse, the shortcut at the right, a default
//   item in bold, separators from the text column. Each item is drawn in a bitmap and copied in one piece (no flicker).
// - Tool bars: every TToolBar of the form hooked, its buttons custom drawn: the same accent box, light under the
//   mouse, strong pressed or checked (checked: while disabled too, fainter); the bar draws only the images (its
//   own edges and background left out). A bar with Transparent off is filled with its Color, one with it on shows its
//   parent. A drop-down button's arrow is Windows' own beside the box, but for a disabled button's (the theme's looks enabled): the submenus' triangle in
//   grey. Its EdgeBorders are 1 px lines in the colour of a status bar's top line.
// - Lists: the accent box on the selected row, in every TListBox (a standard one made owner-drawn; an OnDrawItem gets
//   the row with its ground drawn and never selected: it draws only its text, on a clear brush) and in the row-selecting
//   report TListViews whose drawing the program leaves alone (the row under the mouse stays the list view's own).
//   A disabled list is grey: its ground, its texts and its check boxes, no row marked selected.
// - Status bars: the panels' texts on the bar's Color, the menus' separator between them and along the top.
// - Panels with BorderStyle bsSingle: the 1 px line the theme draws round a list, in the place of the sunken edge, which
//   is 2 px wide (the client area gets the other one), or of the black line without Ctl3D.
// Hooks lists the controls and the class that hooks each. Accent draws the box in a control of the program's own.

interface

uses
  Windows, Graphics, Forms;

type
  // The Images and DisabledImages of a form's tool bar are used for the disabled items and buttons of every menu and
  // tool bar with the same Images, those of the forms made after it too
  TForm = class(Forms.TForm)
  protected
    procedure DoCreate; override;
  end;

// The box under the mouse: an edge of the accent colour darkened round a tint of it on Ground (Strong: chosen, pressed,
// checked), half see-through on it when Disabled
procedure Accent(DC: HDC; const R: TRect; Strong: Boolean; Ground: TColor = clWindow; Disabled: Boolean = False);

implementation

uses
  Messages, Types, SysUtils, Classes, Math, Controls, Menus, ImgList, StdCtrls, ToolWin,
  ComCtrls, CommCtrl, ExtCtrls, Themes, UxTheme;

const
  NoAccel = $0100;            // ODS_NOACCEL
  Gutter = 26;                // the images' column
  TextX = 32;                 // where an item's text starts
  ArrowRoom = 24;             // the submenu arrow
  ShortcutGap = 32;           // between the text and the shortcut
  BarPad = 10;                // beside a menu bar item's text
  TBCDRF_NOBACKGROUND = $00400000;

  TB_GETITEMDROPDOWNRECT = WM_USER + 103;

type
  // a control's window procedure hooked, owned by the control
  TFlatHook = class(TComponent)
  private
    FControl: TControl;
    FOldProc: TWndMethod;
  protected
    procedure WndProc(var Message: TMessage); virtual;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;
  TFlatHookClass = class of TFlatHook;

  // the menus of a form
  TFlatForm = class(TFlatHook)
  protected
    procedure WndProc(var Message: TMessage); override;
  end;

  TFlatToolBar = class(TFlatHook)
  private
    procedure PaintEdges;
  protected
    procedure WndProc(var Message: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TFlatListBox = class(TFlatHook)
  protected
    procedure WndProc(var Message: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TFlatListView = class(TFlatHook)
  private
    FDrawn: Boolean;             // the program draws nothing in this painting
    procedure DrawRow(DC: HDC; Row: Integer);
  protected
    procedure WndProc(var Message: TMessage); override;
  end;

  TFlatStatusBar = class(TFlatHook)
  private
    procedure Paint(DC: HDC);
  protected
    procedure WndProc(var Message: TMessage); override;
  end;

  TFlatPanel = class(TFlatHook)
  protected
    procedure WndProc(var Message: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  // a drawing made in a bitmap and copied in one piece
  TBuffer = record
    DC, Target: HDC;
    Bmp, OldBmp: HBITMAP;
    R: TRect;
  end;

  TFlatPopupList = class(TPopupList)
  protected
    procedure WndProc(var Message: TMessage); override;
  end;

  TMenuItemAccess = class(TMenuItem);
  TControlAccess = class(TControl);
  TWinControlAccess = class(TWinControl);

{$IFNDEF UNICODE}
type
  LONG_PTR = Longint;

function SetWindowLongPtr(Wnd: HWND; Index: Integer; Value: LONG_PTR): LONG_PTR;
begin
  Result := SetWindowLong(Wnd, Index, Value);
end;
{$ENDIF}

var
  ImagesFor, ImagesDisabled: TCustomImageList;
  CheckFont: HFONT;
  BoldFont: TFont;             // ItemFont's, of a default item
  MenuCBT: HHOOK;              // the thread's window creation, for the menus' windows
  MenuOldProc: Pointer;        // the menus' window class's procedure
  BarOpen: Boolean;            // a menu of a menu bar is open ...
  BarItem: TRect;              // ... under this item (screen)

// A moved towards B by T, 0 to 1
function Blend(A, B: TColor; T: Single): TColor;
begin
  A := ColorToRGB(A);
  B := ColorToRGB(B);
  Result := RGB(Round(GetRValue(A) + (GetRValue(B) - GetRValue(A)) * T),
    Round(GetGValue(A) + (GetGValue(B) - GetGValue(A)) * T),
    Round(GetBValue(A) + (GetBValue(B) - GetBValue(A)) * T));
end;

procedure Fill(DC: HDC; const R: TRect; Color: TColor);
begin
  SetBkColor(DC, ColorToRGB(Color));
  ExtTextOut(DC, 0, 0, ETO_OPAQUE, @R, nil, 0, nil);
end;

procedure Text(DC: HDC; const S: string; R: TRect; Flags: Cardinal; Color: TColor);
begin
  SetTextColor(DC, ColorToRGB(Color));
  SetBkMode(DC, TRANSPARENT);
  DrawText(DC, PChar(S), Length(S), R, Flags or DT_SINGLELINE or DT_VCENTER);
end;

// a drawing of R on Target begun, on Result.DC with Target's coordinates, and copied to it
function BeginBuffer(Target: HDC; const R: TRect): TBuffer;
begin
  Result.Target := Target;
  Result.R := R;
  Result.DC := CreateCompatibleDC(Target);
  Result.Bmp := CreateCompatibleBitmap(Target, Max(R.Right - R.Left, 1), Max(R.Bottom - R.Top, 1));
  Result.OldBmp := SelectObject(Result.DC, Result.Bmp);
  SetWindowOrgEx(Result.DC, R.Left, R.Top, nil);
end;

procedure EndBuffer(const B: TBuffer);
begin
  BitBlt(B.Target, B.R.Left, B.R.Top, B.R.Right - B.R.Left, B.R.Bottom - B.R.Top, B.DC, B.R.Left, B.R.Top, SRCCOPY);
  SelectObject(B.DC, B.OldBmp);
  DeleteObject(B.Bmp);
  DeleteDC(B.DC);
end;

// the border of the window Wnd drawn: all of it but its client area, R from 0, 0, filled with Ground
function BeginBorder(Wnd: HWND; Ground: TColor; out R: TRect): TBuffer;
var
  DC: HDC;
  W, C: TRect;
begin
  GetWindowRect(Wnd, W);
  R := Rect(0, 0, W.Right - W.Left, W.Bottom - W.Top);
  Windows.GetClientRect(Wnd, C);
  MapWindowPoints(Wnd, 0, C, 2);
  OffsetRect(C, -W.Left, -W.Top);
  DC := GetWindowDC(Wnd);
  ExcludeClipRect(DC, C.Left, C.Top, C.Right, C.Bottom);
  Result := BeginBuffer(DC, R);
  Fill(Result.DC, R, Ground);
end;

procedure EndBorder(Wnd: HWND; const B: TBuffer);
begin
  EndBuffer(B);
  ReleaseDC(Wnd, B.Target);
end;

function AccentEdge: TColor;
begin
  Result := Blend(clBtnText, clHighlight, 0.7);
end;

// a solid triangle, 7 px wide and 4 deep, round X, Y: pointing down, or right
procedure Triangle(DC: HDC; X, Y: Integer; Down: Boolean; Color: TColor);
var
  I: Integer;
begin
  for I := 0 to 3 do
    if Down then Fill(DC, Rect(X - 3 + I, Y - 2 + I, X + 4 - I, Y - 1 + I), Color)
    else Fill(DC, Rect(X - 2 + I, Y - 3 + I, X - 1 + I, Y + 4 - I), Color);
end;

procedure Accent(DC: HDC; const R: TRect; Strong: Boolean; Ground: TColor; Disabled: Boolean);
const
  Tint: array[Boolean] of Single = (0.12, 0.25);
  Opacity: array[Boolean] of Single = (1, 0.5);
begin
  Fill(DC, R, Blend(Ground, AccentEdge, Opacity[Disabled]));
  Fill(DC, Rect(R.Left + 1, R.Top + 1, R.Right - 1, R.Bottom - 1),
    Blend(Ground, clHighlight, Tint[Strong] * Opacity[Disabled]));
end;

// a list's texts, grey while it is disabled
function RowColor(List: TControl): TColor;
begin
  if List.Enabled then Result := TControlAccess(List).Font.Color else Result := clGrayText;
end;

// the menus' and the tool bars' separators on Ground
function SeparatorColor(Ground: TColor): TColor;
begin
  Result := Blend(Ground, clBtnShadow, 0.6);
end;

function IsBarItem(Item: TMenuItem): Boolean;
begin
  Result := (Item.Parent <> nil) and (Item.Parent.Parent = nil) and (Item.GetParentMenu is TMainMenu);
end;

// an item's text and shortcut: a caption's text after a tab is a key the control handles itself
procedure ItemTexts(Item: TMenuItem; var S, Key: string);
var
  P: Integer;
begin
  S := Item.Caption;
  Key := '';
  P := Pos(#9, S);
  if P > 0 then
  begin
    Key := Copy(S, P + 1, MaxInt);
    S := Copy(S, 1, P - 1);
  end;
  if Item.Count > 0 then Key := ''
  else if Item.ShortCut <> 0 then Key := ShortCutToText(Item.ShortCut);
end;

// the menus' font, bold for a default item
function ItemFont(Item: TMenuItem): HFONT;
begin
  Result := Screen.MenuFont.Handle;
  if not Item.Default then Exit;
  if BoldFont = nil then BoldFont := TFont.Create;
  BoldFont.Assign(Screen.MenuFont);
  BoldFont.Style := [fsBold];
  Result := BoldFont.Handle;
end;

function TextHeight(DC: HDC): Integer;
var
  TM: TTextMetric;
begin
  GetTextMetrics(DC, TM);
  Result := TM.tmHeight;
end;

procedure Measure(Item: TMenuItem; var W, H: UINT);
var
  DC: HDC;
  S, Key: string;
  R: TRect;
  TW, KW, TH: Integer;
begin
  if Item.IsLine then
  begin
    W := 16;
    H := 9;
    Exit;
  end;
  ItemTexts(Item, S, Key);
  DC := GetDC(0);
  try
    SelectObject(DC, ItemFont(Item));
    TH := TextHeight(DC);
    R := Rect(0, 0, 0, 0);
    DrawText(DC, PChar(S), Length(S), R, DT_CALCRECT or DT_SINGLELINE);
    TW := R.Right;
    R := Rect(0, 0, 0, 0);
    if Key <> '' then DrawText(DC, PChar(Key), Length(Key), R, DT_CALCRECT or DT_SINGLELINE or DT_NOPREFIX);
    KW := R.Right;
  finally
    ReleaseDC(0, DC);
  end;
  if IsBarItem(Item) then
  begin
    W := TW + 2 * BarPad;
    H := TH + 6;
  end
  else
  begin
    W := TextX + TW + ArrowRoom;
    if KW > 0 then Inc(W, ShortcutGap + KW);
    H := TH + 7;
  end;
  Dec(W, GetSystemMetrics(SM_CXMENUCHECK) - 1);   // Windows adds its check column to an owner-drawn item
end;

// Windows 10 and 11's check mark and radio bullet (their icon font)
procedure DrawCheck(DC: HDC; R: TRect; Radio: Boolean; Color: TColor);
const
  Glyphs: array[Boolean] of Word = ($E73E, $E915);
var
  W: WideChar;
begin
  if CheckFont = 0 then
    CheckFont := CreateFont(-16, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS,
      CLIP_DEFAULT_PRECIS, 5 {CLEARTYPE_QUALITY}, DEFAULT_PITCH, 'Segoe MDL2 Assets');
  SelectObject(DC, CheckFont);
  W := WideChar(Glyphs[Radio]);
  SetTextColor(DC, ColorToRGB(Color));
  DrawTextW(DC, @W, 1, R, DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

procedure Draw(Item: TMenuItem; DC: HDC; const R: TRect; State: UINT);
var
  Disabled, Checked: Boolean;
  Fore: TColor;
  Flags: Cardinal;
  CR: TRect;
  S, Key: string;
  Images: TCustomImageList;
  List: HIMAGELIST;
  Style: UINT;
  Font: HFONT;
begin
  Disabled := State and (ODS_DISABLED or ODS_GRAYED) <> 0;
  Checked := State and ODS_CHECKED <> 0;
  if Disabled or (State and ODS_INACTIVE <> 0) then Fore := clGrayText else Fore := clMenuText;
  Flags := 0;
  if State and NoAccel <> 0 then Flags := DT_HIDEPREFIX;
  Font := ItemFont(Item);
  SelectObject(DC, Font);
  Fill(DC, R, clWindow);
  ItemTexts(Item, S, Key);
  if IsBarItem(Item) then
  begin
    // open: a frame open at the bottom towards its menu; under the mouse: the accent box
    if not Disabled then
      if State and ODS_SELECTED <> 0 then
    begin
      Fill(DC, R, clBtnShadow);
      Fill(DC, Rect(R.Left + 1, R.Top + 1, R.Right - 1, R.Bottom), clWindow);
    end
    else if State and ODS_HOTLIGHT <> 0 then
      Accent(DC, R, False);
    Text(DC, S, R, Flags or DT_CENTER, Fore);
    Exit;
  end;
  if Item.IsLine then
  begin
    Fill(DC, Rect(R.Left + TextX - 4, (R.Top + R.Bottom) div 2, R.Right, (R.Top + R.Bottom) div 2 + 1),
      SeparatorColor(clWindow));
    Exit;
  end;
  if (State and ODS_SELECTED <> 0) and not Disabled then Accent(DC, R, True);
  CR := Rect(R.Left + 2, R.Top + 2, R.Left + Gutter - 2, R.Bottom - 2);
  if Checked then Accent(DC, CR, True, clWindow, Disabled);
  Images := Item.GetImageList;
  if (Images <> nil) and (Item.ImageIndex >= 0) and (Item.ImageIndex < Images.Count) then
  begin
    List := Images.Handle;
    Style := ILD_TRANSPARENT;
    if Disabled then
      if (Images = ImagesFor) and (ImagesDisabled <> nil) then List := ImagesDisabled.Handle
      else Style := Style or ILD_BLEND50;
    ImageList_Draw(List, Item.ImageIndex, DC, R.Left + (Gutter - Images.Width) div 2,
      R.Top + (R.Bottom - R.Top - Images.Height) div 2, Style);
  end
  else if Checked then
    DrawCheck(DC, CR, Item.RadioItem, Fore);
  SelectObject(DC, Font);
  Text(DC, S, Rect(R.Left + TextX, R.Top, R.Right - ArrowRoom, R.Bottom), Flags or DT_LEFT, Fore);
  if Key <> '' then
    Text(DC, Key, Rect(R.Left + TextX, R.Top, R.Right - ArrowRoom, R.Bottom), DT_RIGHT or DT_NOPREFIX, Fore);
  // a submenu's arrow, centred in its room (Windows' own is clipped off: HandleMenuMessage)
  if Item.Count > 0 then Triangle(DC, R.Right - ArrowRoom div 2, (R.Top + R.Bottom) div 2, False, Fore);
end;

procedure SetGround(Menu: HMENU);
var
  MI: TMenuInfo;
begin
  FillChar(MI, SizeOf(MI), 0);
  MI.cbSize := SizeOf(MI);
  MI.fMask := MIM_BACKGROUND;
  MI.hbrBack := GetSysColorBrush(COLOR_WINDOW);
  SetMenuInfo(Menu, MI);
end;

// Form's menu bar on the menus' ground, drawn again only when its menu does not have it yet: the VCL calls for this at
// each change of any item, one in a closed submenu too, and draws a bar whose own items changed itself
procedure ShowBar(Form: TForm);
var
  MI: TMenuInfo;
begin
  if (Form.Menu = nil) or not Form.HandleAllocated then Exit;
  FillChar(MI, SizeOf(MI), 0);
  MI.cbSize := SizeOf(MI);
  MI.fMask := MIM_BACKGROUND;
  if GetMenuInfo(Form.Menu.Handle, MI) and (MI.hbrBack = GetSysColorBrush(COLOR_WINDOW)) then Exit;
  SetGround(Form.Menu.Handle);
  DrawMenuBar(Form.Handle);
end;

// Menu's items, or the popup menus' with no Menu: True when one was measured or drawn
function HandleMenuMessage(var Message: TMessage; Menu: TMenu): Boolean;

  function Find(ID: UINT): TMenuItem;
  var
    I: Integer;
  begin
    Result := nil;
    if Menu <> nil then Result := Menu.FindItem(ID, fkCommand)
    else
      for I := 0 to PopupList.Count - 1 do
      begin
        Result := TPopupMenu(PopupList[I]).FindItem(ID, fkCommand);
        if Result <> nil then Exit;
      end;
  end;

var
  Item: TMenuItem;
  B: TBuffer;
begin
  Result := False;
  case Message.Msg of
    WM_INITMENUPOPUP:
      if HiWord(Message.LParam) = 0 then SetGround(HMENU(Message.WParam));   // not the window menu
    WM_MEASUREITEM:
      with PMeasureItemStruct(Message.LParam)^ do
        if CtlType = ODT_MENU then
        begin
          Item := Find(itemID);
          Result := Item <> nil;
          if Result then Measure(Item, itemWidth, itemHeight);
        end;
    WM_DRAWITEM:
      with PDrawItemStruct(Message.LParam)^ do
        if CtlType = ODT_MENU then
        begin
          Item := Find(itemID);
          Result := Item <> nil;
          if Result then
          begin
            B := BeginBuffer(hDC, rcItem);
            Draw(Item, B.DC, rcItem, itemState);
            EndBuffer(B);
            // Windows draws a submenu's arrow after the item, white on a selected one: kept off the item
            if (Item.Count > 0) and not IsBarItem(Item) then ExcludeClipRect(hDC, rcItem.Left, rcItem.Top, rcItem.Right, rcItem.Bottom);
          end;
        end;
  end;
  if Result then Message.Result := 1;
end;

{ TFlatHook }

constructor TFlatHook.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FControl := TControl(AOwner);
  FOldProc := FControl.WindowProc;
  FControl.WindowProc := WndProc;
end;

destructor TFlatHook.Destroy;
var
  P: TWndMethod;
begin
  P := FControl.WindowProc;
  if TMethod(P).Data = Self then FControl.WindowProc := FOldProc;
  inherited Destroy;
end;

procedure TFlatHook.WndProc(var Message: TMessage);
begin
  FOldProc(Message);
end;

{ TFlatToolBar }

constructor TFlatToolBar.Create(AOwner: TComponent);
var
  I: Integer;
begin
  inherited Create(AOwner);
  with TToolBar(AOwner) do
  begin
    if DisabledImages <> nil then
    begin
      ImagesFor := Images;
      ImagesDisabled := DisabledImages;
    end
    else if Images = ImagesFor then
      DisabledImages := ImagesDisabled;
    {$IFDEF UNICODE}
    // clWindow, the default, is not in a form file: Delphi 7 loads the bar with it, RAD Studio with its parent's Color
    if not ParentColor and (Parent <> nil) and (Color = TControlAccess(Parent).Color) then Color := clWindow;
    {$ENDIF}
    // one style only: the VCL keeps 1 px for an edge
    if EdgeOuter <> esNone then
    begin
      EdgeInner := esRaised;
      EdgeOuter := esNone;
    end;
    // a separator's 1 px line has a middle only in an odd width (the default is 8)
    for I := 0 to ButtonCount - 1 do
      with Buttons[I] do
        if (Style in [tbsSeparator, tbsDivider]) and (Width > 0) and not Odd(Width) then Width := Width - 1;
    if HandleAllocated then Perform(TB_SETEXTENDEDSTYLE, TBSTYLE_EX_DOUBLEBUFFER, TBSTYLE_EX_DOUBLEBUFFER);
    Invalidate;
  end;
end;

// the bar's border in the VCL's place, the lines and the ground of its BorderWidth, copied in one piece: over the VCL's
// own, darker edge a line would blink at each change of a button's image or text and each sizing
procedure TFlatToolBar.PaintEdges;
var
  Bar: TToolBar;
  R: TRect;
  Color: TColor;
  B: TBuffer;
begin
  Bar := TToolBar(FControl);
  B := BeginBorder(Bar.Handle, Bar.Color, R);
  if Bar.EdgeInner <> esNone then
  begin
    Color := SeparatorColor(clBtnFace);
    if ebLeft in Bar.EdgeBorders then Fill(B.DC, Rect(0, 0, 1, R.Bottom), Color);
    if ebTop in Bar.EdgeBorders then Fill(B.DC, Rect(0, 0, R.Right, 1), Color);
    if ebRight in Bar.EdgeBorders then Fill(B.DC, Rect(R.Right - 1, 0, R.Right, R.Bottom), Color);
    if ebBottom in Bar.EdgeBorders then Fill(B.DC, Rect(0, R.Bottom - 1, R.Right, R.Bottom), Color);
  end;
  EndBorder(Bar.Handle, B);
end;

// a tool button's accent box, the bar then drawing its image and drop-down arrow, a disabled arrow again; once the bar
// is painted its separators again, a lighter line than the theme's. The bar paints through Windows' own buffer, its
// ground too, and nothing is erased on the screen: it would show empty until its buttons are drawn
procedure TFlatToolBar.WndProc(var Message: TMessage);
var
  Bar: TToolBar;
  CD: PNMTBCustomDraw;
  DC: HDC;

  // the box of the button drawn now (at R), if its state has one
  function Box(const R: TRect): Boolean;
  var
    S: UINT;
  begin
    S := CD^.nmcd.uItemState;
    if S and CDIS_DISABLED <> 0 then S := S and CDIS_CHECKED;
    Result := S and (CDIS_SELECTED or CDIS_CHECKED or CDIS_HOT) <> 0;
    if Result then
      Accent(DC, R, S and (CDIS_SELECTED or CDIS_CHECKED) <> 0, Bar.Color, CD^.nmcd.uItemState and CDIS_DISABLED <> 0);
  end;

  procedure DropDownArrow;
  var
    I, Saved: Integer;
    B: TTBButton;
    R, All: TRect;
    Color: TColor;
    Disabled: Boolean;
  begin
    Disabled := CD^.nmcd.uItemState and CDIS_DISABLED <> 0;
    if UseThemes and not Disabled then Exit;
    I := Bar.Perform(TB_COMMANDTOINDEX, CD^.nmcd.dwItemSpec, 0);
    if (Bar.Perform(TB_GETBUTTON, I, LPARAM(@B)) = 0) or (B.fsStyle and TBSTYLE_DROPDOWN = 0) or
      (Bar.Perform(TB_GETITEMDROPDOWNRECT, I, LPARAM(@R)) = 0) or (Bar.Perform(TB_GETITEMRECT, I, LPARAM(@All)) = 0) then Exit;
    Saved := SaveDC(DC);
    IntersectClipRect(DC, R.Left, R.Top, R.Right, R.Bottom);
    if not Box(All) then Fill(DC, R, Bar.Color);
    if Disabled then Color := clGrayText else Color := clBtnText;
    Triangle(DC, (R.Left + R.Right) div 2 - 1, (R.Top + R.Bottom) div 2, True, Color);
    RestoreDC(DC, Saved);
  end;

  // A row that ends at a separator has it as a line below the row. Windows' rectangle of it is at the left of that row,
  // with the gap below, as high as the separator is wide; its own lines are at the row's end and in the gap
  procedure Separators;
  var
    I, Middle, RowEnd: Integer;
    B: TTBButton;
    R: TRect;
  begin
    RowEnd := 0;
    for I := 0 to Bar.Perform(TB_BUTTONCOUNT, 0, 0) - 1 do
      if (Bar.Perform(TB_GETBUTTON, I, LPARAM(@B)) <> 0) and (B.fsState and TBSTATE_HIDDEN = 0) and
        (Bar.Perform(TB_GETITEMRECT, I, LPARAM(@R)) <> 0) then
        if B.fsStyle and TBSTYLE_SEP = 0 then
          RowEnd := R.Right
        else if B.fsState and TBSTATE_WRAP <> 0 then
        begin
          Fill(DC, Rect(RowEnd, R.Top, Bar.ClientWidth, R.Bottom), Bar.Color);
          R := Rect(0, R.Bottom - (R.Right - R.Left), Bar.ClientWidth, R.Bottom);
          Fill(DC, R, Bar.Color);
          Middle := (R.Top + R.Bottom) div 2;
          Fill(DC, Rect(R.Left + 2, Middle, R.Right - 2, Middle + 1), SeparatorColor(Bar.Color));
          RowEnd := 0;
        end
        else
        begin
          Fill(DC, R, Bar.Color);
          Middle := (R.Left + R.Right) div 2;   // the middle of an odd width
          Fill(DC, Rect(Middle, R.Top + 2, Middle + 1, R.Bottom - 2), SeparatorColor(Bar.Color));
          RowEnd := R.Right;
        end;
  end;

begin
  case Message.Msg of
    WM_ERASEBKGND:
      begin
        Message.Result := 1;
        Exit;
      end;
    WM_NCPAINT:
      begin
        PaintEdges;
        Message.Result := 0;
        Exit;
      end;
  end;
  if (Message.Msg <> CN_NOTIFY) or (TWMNotify(Message).NMHdr^.code <> NM_CUSTOMDRAW) then
  begin
    inherited WndProc(Message);
    // a bar with a BorderWidth or EdgeBorders loses the style when it is sized, the first time too
    if Message.Msg = WM_SIZE then FControl.Perform(TB_SETEXTENDEDSTYLE, TBSTYLE_EX_DOUBLEBUFFER, TBSTYLE_EX_DOUBLEBUFFER);
    Exit;
  end;
  Bar := TToolBar(FControl);
  CD := PNMTBCustomDraw(TWMNotify(Message).NMHdr);
  DC := CD^.nmcd.hdc;
  Message.Result := CDRF_DODEFAULT;
  case CD^.nmcd.dwDrawStage of
    CDDS_PREPAINT:
      begin
        // an opaque bar's ground is its Color: the theme's background, or with ShowCaptions (TBSTYLE_TRANSPARENT)
        // the parent's, would show otherwise
        if not Bar.Transparent then Fill(DC, Bar.ClientRect, Bar.Color);
        Message.Result := CDRF_NOTIFYITEMDRAW or CDRF_NOTIFYPOSTPAINT;
      end;
    CDDS_POSTPAINT:
      Separators;
    CDDS_ITEMPREPAINT:
      begin
        Box(CD^.nmcd.rc);
        Message.Result := CDRF_NOTIFYPOSTPAINT or TBCDRF_NOBACKGROUND or TBCDRF_NOEDGES or TBCDRF_NOOFFSET;
      end;
    CDDS_ITEMPOSTPAINT:
      DropDownArrow;
  end;
end;

{ TFlatListBox }

constructor TFlatListBox.Create(AOwner: TComponent);
var
  DC: HDC;
begin
  inherited Create(AOwner);
  with TListBox(AOwner) do
    if Style = lbStandard then
    begin
      Style := lbOwnerDrawFixed;
      // the box's edge above and below the text
      DC := GetDC(0);
      SelectObject(DC, Font.Handle);
      ItemHeight := TextHeight(DC) + 2;
      ReleaseDC(0, DC);
    end;
end;

procedure TFlatListBox.WndProc(var Message: TMessage);
var
  List: TListBox;
  D: TDrawItemStruct;
  B: TBuffer;
  M: TMessage;
  Ground: TColor;
begin
  List := TListBox(FControl);
  if List.Enabled then Ground := List.Color else Ground := clBtnFace;
  if (Message.Msg = CN_DRAWITEM) and (Integer(PDrawItemStruct(Message.LParam)^.itemID) >= 0) then
  begin
    D := PDrawItemStruct(Message.LParam)^;
    B := BeginBuffer(D.hDC, D.rcItem);
    Fill(B.DC, D.rcItem, Ground);
    if List.Enabled and (D.itemState and ODS_SELECTED <> 0) then Accent(B.DC, D.rcItem, True, Ground);
    if Assigned(List.OnDrawItem) then
    begin
      D.hDC := B.DC;
      D.itemState := D.itemState and not (ODS_SELECTED or ODS_FOCUS);
      M := Message;
      M.LParam := LPARAM(@D);
      inherited WndProc(M);
    end
    else
    begin
      SelectObject(B.DC, List.Font.Handle);
      Inc(D.rcItem.Left, 2);
      Text(B.DC, List.Items[D.itemID], D.rcItem, DT_NOPREFIX, RowColor(List));
    end;
    EndBuffer(B);
    Message.Result := 1;
  end
  else
  begin
    inherited WndProc(Message);
    // the ground under the rows
    if (Message.Msg = CN_CTLCOLORLISTBOX) and not List.Enabled then Message.Result := GetSysColorBrush(COLOR_BTNFACE);
  end;
end;

{ TFlatListView }

// the row's check box, image and texts on its accent box (none in a disabled list), where the list puts them
procedure TFlatListView.DrawRow(DC: HDC; Row: Integer);
const
  Aligns: array[TAlignment] of Cardinal = (DT_LEFT, DT_RIGHT, DT_CENTER);
var
  List: TListView;
  Item: TListItem;
  I, W, H: Integer;
  S: string;

  // Part (LVIR_...) of column Col of the row
  function Part(Col, Part: Integer): TRect;
  begin
    Result := Rect(Part, Col, 0, 0);
    if Col = 0 then List.Perform(LVM_GETITEMRECT, Row, LPARAM(@Result))
    else List.Perform(LVM_GETSUBITEMRECT, Row, LPARAM(@Result));
  end;

  // image Index of the list's image list Kind (LVSIL_...) at X, or 3 px before it
  procedure Image(Kind, Index, X: Integer; Before: Boolean);
  const
    Styles: array[Boolean] of UINT = (ILD_TRANSPARENT or ILD_BLEND50, ILD_TRANSPARENT);
  var
    Images: HIMAGELIST;
    R: TRect;
  begin
    Images := HIMAGELIST(List.Perform(LVM_GETIMAGELIST, Kind, 0));
    if (Images = 0) or (Index < 0) then Exit;
    ImageList_GetIconSize(Images, W, H);
    if Before then Dec(X, W + 3);
    R := Part(0, LVIR_BOUNDS);
    ImageList_DrawEx(Images, Index, DC, X, (R.Top + R.Bottom - H) div 2, 0, 0, CLR_NONE, ColorToRGB(clBtnFace),
      Styles[List.Enabled]);
  end;

  procedure Cell(const S: string; const R: TRect; Left, Right: Integer; Align: TAlignment);
  begin
    Text(DC, S, Rect(R.Left + Left, R.Top, R.Right - Right, R.Bottom),
      Aligns[Align] or DT_NOPREFIX or DT_END_ELLIPSIS, RowColor(List));
  end;

begin
  List := TListView(FControl);
  Item := List.Items[Row];
  if List.Enabled then Accent(DC, Part(0, LVIR_BOUNDS), True, List.Color);
  Image(LVSIL_STATE, List.Perform(LVM_GETITEMSTATE, Row, LVIS_STATEIMAGEMASK) shr 12 - 1, Part(0, LVIR_ICON).Left, True);
  Image(LVSIL_SMALL, Item.ImageIndex, Part(0, LVIR_ICON).Left, False);
  SelectObject(DC, List.Font.Handle);
  Cell(Item.Caption, Part(0, LVIR_LABEL), 2, 2, taLeftJustify);
  for I := 1 to List.Columns.Count - 1 do
  begin
    if I <= Item.SubItems.Count then S := Item.SubItems[I - 1] else S := '';
    Cell(S, Part(I, LVIR_LABEL), 6, 8, List.Columns[I].Alignment);
  end;
end;

// the selected row and a disabled list's rows are drawn here: a theme's own selection stays, whatever the state a
// custom draw gives back
procedure TFlatListView.WndProc(var Message: TMessage);
var
  List: TListView;
  CD: PNMLVCustomDraw;
  Row: Integer;
begin
  inherited WndProc(Message);
  if (Message.Msg <> CN_NOTIFY) or (TWMNotify(Message).NMHdr^.code <> NM_CUSTOMDRAW) then Exit;
  List := TListView(FControl);
  CD := PNMLVCustomDraw(TWMNotify(Message).NMHdr);
  case CD^.nmcd.dwDrawStage of
    CDDS_PREPAINT:
      begin
        FDrawn := (Message.Result = CDRF_DODEFAULT) and (List.ViewStyle = vsReport) and List.RowSelect;
        if FDrawn then Message.Result := CDRF_NOTIFYITEMDRAW;
      end;
    CDDS_ITEMPREPAINT:
      if FDrawn then
      begin
        Row := CD^.nmcd.dwItemSpec;
        if not List.Enabled or
          (List.Perform(LVM_GETITEMSTATE, Row, LVIS_SELECTED) <> 0) and (List.Focused or not List.HideSelection) then
        begin
          DrawRow(CD^.nmcd.hdc, Row);
          Message.Result := CDRF_SKIPDEFAULT;
        end;
      end;
  end;
end;

{ TFlatStatusBar }

procedure TFlatStatusBar.Paint(DC: HDC);
const
  Aligns: array[TAlignment] of Cardinal = (DT_LEFT, DT_RIGHT, DT_CENTER);
var
  Bar: TStatusBar;
  I, J, K: Integer;
  R, C: TRect;
  D: TDrawItemStruct;
begin
  Bar := TStatusBar(FControl);
  C := Bar.ClientRect;
  Fill(DC, C, Bar.Color);
  Fill(DC, Rect(C.Left, C.Top, C.Right, C.Top + 1), SeparatorColor(Bar.Color));
  SelectObject(DC, Bar.Font.Handle);
  if Bar.SimplePanel then Text(DC, Bar.SimpleText, Rect(C.Left + 2, C.Top, C.Right, C.Bottom), DT_NOPREFIX, Bar.Font.Color)
  else
    for I := 0 to Bar.Panels.Count - 1 do
      if Bar.Perform(SB_GETRECT, I, LPARAM(@R)) <> 0 then
      begin
        if Bar.Panels[I].Style = psOwnerDraw then
        begin
          FillChar(D, SizeOf(D), 0);
          D.itemID := I;
          D.hwndItem := Bar.Handle;
          D.hDC := DC;
          D.rcItem := R;
          Bar.Perform(CN_DRAWITEM, 0, LPARAM(@D));
        end
        else
          Text(DC, Bar.Panels[I].Text, Rect(R.Left + 2, C.Top, R.Right - 2, C.Bottom),
            Aligns[Bar.Panels[I].Alignment] or DT_NOPREFIX, Bar.Font.Color);
        if I < Bar.Panels.Count - 1 then
          Fill(DC, Rect(R.Right, C.Top + 3, R.Right + 1, C.Bottom - 3), SeparatorColor(Bar.Color));
      end;
  // the size grip: dots in a triangle
  if (GetWindowLong(Bar.Handle, GWL_STYLE) and SBARS_SIZEGRIP <> 0) and not IsZoomed(GetParentForm(Bar).Handle) then
    for J := 0 to 2 do
      for K := 0 to J do
        Fill(DC, Rect(C.Right - 4 - 4 * K, C.Bottom - 12 + 4 * J, C.Right - 2 - 4 * K, C.Bottom - 10 + 4 * J), clBtnShadow);
end;

procedure TFlatStatusBar.WndProc(var Message: TMessage);
var
  PS: TPaintStruct;
  DC: HDC;
  B: TBuffer;
begin
  case Message.Msg of
    WM_ERASEBKGND:
      Message.Result := 1;
    WM_PAINT:
      begin
        DC := HDC(Message.WParam);
        if DC = 0 then DC := BeginPaint(TStatusBar(FControl).Handle, PS);
        B := BeginBuffer(DC, FControl.ClientRect);
        Paint(B.DC);
        EndBuffer(B);
        if Message.WParam = 0 then EndPaint(TStatusBar(FControl).Handle, PS);
        Message.Result := 0;
      end;
  else
    inherited WndProc(Message);
  end;
end;

{ TFlatPanel }

// the line a theme draws round a list
function ListEdge(Wnd: HWND): TColor;
var
  Theme: HTHEME;
  Color: COLORREF;
begin
  Result := clBtnShadow;
  if not {$IFDEF UNICODE}StyleServices.Enabled{$ELSE}ThemeServices.ThemesEnabled{$ENDIF} then Exit;
  Theme := OpenThemeData(Wnd, 'ListView');
  if Theme = 0 then Exit;
  if GetThemeColor(Theme, 0, 0, TMT_BORDERCOLOR, Color) = S_OK then Result := Color;
  CloseThemeData(Theme);
end;

// a window that is there already works its border out again
constructor TFlatPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  with TPanel(AOwner) do
    if HandleAllocated then
      SetWindowPos(Handle, 0, 0, 0, 0, 0, SWP_FRAMECHANGED or SWP_NOMOVE or SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
end;

// the border's size and its drawing, both in the window's place. A panel with a BevelKind has its bevel in the border
// too: left to it
procedure TFlatPanel.WndProc(var Message: TMessage);
var
  Panel: TPanel;
  R: TRect;
begin
  Panel := TPanel(FControl);
  if ((Message.Msg <> WM_NCCALCSIZE) and (Message.Msg <> WM_NCPAINT)) or (Panel.BorderStyle <> bsSingle) or
    (TWinControlAccess(Panel).BevelKind <> bkNone) then
  begin
    inherited WndProc(Message);
    Exit;
  end;
  // the first rectangle, of the one or the three given, is the window's and becomes the client area's
  if Message.Msg = WM_NCCALCSIZE then InflateRect(PRect(Message.LParam)^, -1, -1)
  else EndBorder(Panel.Handle, BeginBorder(Panel.Handle, ListEdge(Panel.Handle), R));
  Message.Result := 0;
end;

{ TFlatForm }

// the top edge of a menu's frame under the open bar item in the menu's ground: the item's frame goes on into the
// menu (DC: a WM_PRINT's, else the window's)
procedure OpenMenuGap(Wnd: HWND; PrintDC: HDC);
var
  W: TRect;
  L, R: Integer;
  DC: HDC;
begin
  if not BarOpen then Exit;
  GetWindowRect(Wnd, W);
  if Abs(W.Top - BarItem.Bottom) > 1 then Exit;   // a submenu, or a menu elsewhere
  L := Max(BarItem.Left + 1, W.Left + 1);
  R := Min(BarItem.Right - 1, W.Right - 1);
  if R <= L then Exit;
  if PrintDC <> 0 then DC := PrintDC else DC := GetWindowDC(Wnd);
  Fill(DC, Rect(L - W.Left, 0, R - W.Left, 1), clWindow);
  if PrintDC = 0 then ReleaseDC(Wnd, DC);
end;

function MenuWndProc(Wnd: HWND; Msg: UINT; WParam: WPARAM; LParam: LPARAM): LRESULT; stdcall;
begin
  Result := CallWindowProc(MenuOldProc, Wnd, Msg, WParam, LParam);
  if (Msg = WM_NCPAINT) or ((Msg = WM_PRINT) and (LParam and PRF_NONCLIENT <> 0)) then
    if Msg = WM_PRINT then OpenMenuGap(Wnd, HDC(WParam)) else OpenMenuGap(Wnd, 0);
end;

// each menu window (class #32768) made by the thread gets MenuWndProc
function MenuCBTProc(Code: Integer; WParam: WPARAM; LParam: LPARAM): LRESULT; stdcall;
var
  Cls: array[0..7] of Char;
  Old: Pointer;
begin
  if (Code = HCBT_CREATEWND) and (GetClassName(HWND(WParam), Cls, Length(Cls)) = 6) and (StrComp(Cls, '#32768') = 0) then
  begin
    Old := Pointer(SetWindowLongPtr(HWND(WParam), GWL_WNDPROC, LONG_PTR(@MenuWndProc)));
    if Old <> @MenuWndProc then MenuOldProc := Old;
  end;
  Result := CallNextHookEx(MenuCBT, Code, WParam, LParam);
end;

procedure TFlatForm.WndProc(var Message: TMessage);
var
  Form: TForm;
  Bar: HMENU;
  I: Integer;
begin
  Form := TForm(FControl);
  // a menu of the bar opens or closes: where its item is, for OpenMenuGap
  if ((Message.Msg = WM_INITMENUPOPUP) and (HiWord(Message.LParam) = 0)) or (Message.Msg = WM_UNINITMENUPOPUP) then
  begin
    Bar := GetMenu(Form.Handle);
    for I := 0 to GetMenuItemCount(Bar) - 1 do
      if GetSubMenu(Bar, I) = HMENU(Message.WParam) then
        BarOpen := (Message.Msg = WM_INITMENUPOPUP) and GetMenuItemRect(Form.Handle, Bar, I, BarItem);
  end;
  if not HandleMenuMessage(Message, Form.Menu) then inherited WndProc(Message);
  // the VCL makes the bar's menu again when its items change
  if Message.Msg = CM_MENUCHANGED then ShowBar(Form);
end;

{ TFlatPopupList }

procedure TFlatPopupList.WndProc(var Message: TMessage);
begin
  if not HandleMenuMessage(Message, nil) then inherited WndProc(Message);
end;

{ TForm }

const
  Hooks: array[0..4] of record
    Control: TControlClass;
    Hook: TFlatHookClass;
  end = (
    (Control: TToolBar; Hook: TFlatToolBar),
    (Control: TListBox; Hook: TFlatListBox),
    (Control: TListView; Hook: TFlatListView),
    (Control: TStatusBar; Hook: TFlatStatusBar),
    (Control: TPanel; Hook: TFlatPanel));

procedure TForm.DoCreate;
var
  Old: TPopupList;
  C: TComponent;
  I, J: Integer;
begin
  if not (PopupList is TFlatPopupList) then
  begin
    // the popup menus made so far move to the new list (each removal from the old one frees its window at the last)
    Old := PopupList;
    PopupList := TFlatPopupList.Create;
    while Old.Count > 0 do
    begin
      PopupList.Add(Old[0]);
      Old.Remove(Old[0]);
    end;
    Old.Free;
  end;
  if MenuCBT = 0 then MenuCBT := SetWindowsHookEx(WH_CBT, @MenuCBTProc, 0, GetCurrentThreadId);
  TFlatForm.Create(Self);
  for I := 0 to ComponentCount - 1 do
  begin
    C := Components[I];
    if C is TMenu then
    begin
      TMenu(C).OwnerDraw := True;
      // OwnerDraw makes the submenus again, not the bar's own items: a change of the first one does
      if TMenu(C).Items.Count > 0 then TMenuItemAccess(TMenu(C).Items[0]).MenuChanged(True);
    end
    else
      for J := Low(Hooks) to High(Hooks) do
        if C is Hooks[J].Control then Hooks[J].Hook.Create(C);
  end;
  ShowBar(Self);
  inherited DoCreate;
end;

initialization
finalization
  if CheckFont <> 0 then DeleteObject(CheckFont);
  BoldFont.Free;
  if MenuCBT <> 0 then UnhookWindowsHookEx(MenuCBT);

end.
