unit LfsUIStudio_Toggle;

// A switch between a few names, one of them chosen, that lies over another control (Code / Test over the studio's
// editor): the names side by side, each in a square box, the chosen one in the accent box of the studio's tool bars
// (FlatLook_Ui), the one under the mouse with that box's tint in its own border. What is under it shows through while
// the mouse is elsewhere; under the mouse it fades in until it is opaque. A click on another name chooses it (OnChange),
// unless it is disabled: grey.
// - Its window is a layered child window, which Windows blends with what is under it: from Windows 8 on, in a program
//   whose manifest names Windows 8 (supportedOS). Without that it is always opaque.
// - It never takes the focus.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, ExtCtrls, Math, LfsClock;

type
  TOverlayToggle = class(TCustomControl)
  private
    FItems: TStringList;
    FItemIndex: Integer;
    FHot: Integer; // the name under the mouse, -1 for none
    FDisabled: set of Byte;
    FAlpha: Integer; // the opacity now, up to 255
    FFade: TLfsTimer; // runs while the opacity changes
    FOnChange: TNotifyEvent;
    procedure SetItemIndex(Value: Integer);
    function GetItemEnabled(Index: Integer): boolean;
    procedure SetItemEnabled(Index: Integer; Value: boolean);
    procedure SetHot(Value: Integer);
    function TargetAlpha: Integer;
    procedure Fade(Sender: TObject);
    procedure ApplyAlpha;
    function ItemAt(X: Integer): Integer;
    procedure DrawItem(Index: Integer);
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // The names to choose from, the first one chosen; the control takes the size they need
    procedure SetItems(const Names: array of string);
    // The name chosen, from 0; set by the program it raises no OnChange
    property ItemIndex: Integer read FItemIndex write SetItemIndex;
    // A click chooses it
    property ItemEnabled[Index: Integer]: boolean read GetItemEnabled write SetItemEnabled;
    // Another name was clicked
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

uses
  FlatLook_Ui;

const
  ItemWidth = 44; // from one name's box to the next: two boxes share the line between them
  ItemHeight = 21;
  IdleAlpha = 130; // the opacity while the mouse is elsewhere
  FadeTime = 15; // ms between two steps
  FadeStep = 25; // of the opacity

constructor TOverlayToggle.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque] - [csDoubleClicks];
  DoubleBuffered := true;
  TabStop := false;
  Cursor := crHandPoint;
  FItems := TStringList.Create;
  FHot := -1;
  FAlpha := IdleAlpha;
  FFade := LfsNewTimer(Self, Fade, FadeTime);
end;

destructor TOverlayToggle.Destroy;
begin
  FreeAndNil(FItems);
  inherited;
end;

procedure TOverlayToggle.SetItems(const Names: array of string);
var
  i: Integer;
begin
  FItems.Clear;
  for i := 0 to High(Names) do
    FItems.Add(Names[i]);
  FItemIndex := 0;
  SetBounds(Left, Top, FItems.Count * ItemWidth + 1, ItemHeight);
  Invalidate;
end;

procedure TOverlayToggle.SetItemIndex(Value: Integer);
begin
  if Value = FItemIndex then exit;
  FItemIndex := Value;
  Invalidate;
end;

function TOverlayToggle.GetItemEnabled(Index: Integer): boolean;
begin
  Result := not (Index in FDisabled);
end;

procedure TOverlayToggle.SetItemEnabled(Index: Integer; Value: boolean);
begin
  if Value = ItemEnabled[Index] then exit;
  if Value then Exclude(FDisabled, Index) else Include(FDisabled, Index);
  Invalidate;
end;

{ The opacity }

function TOverlayToggle.TargetAlpha: Integer;
begin
  if FHot >= 0 then Result := 255 else Result := IdleAlpha;
end;

// A step towards the opacity wanted
procedure TOverlayToggle.Fade(Sender: TObject);
begin
  if FAlpha < TargetAlpha then
    FAlpha := Min(TargetAlpha, FAlpha + FadeStep)
  else
    FAlpha := Max(TargetAlpha, FAlpha - FadeStep);
  ApplyAlpha;
  FFade.Enabled := FAlpha <> TargetAlpha;
end;

procedure TOverlayToggle.ApplyAlpha;
begin
  if HandleAllocated then Windows.SetLayeredWindowAttributes(Handle, 0, FAlpha, LWA_ALPHA);
end;

// Layered once the window is there: a Windows that has no layered child windows leaves the style out and the window
// as it is, where making it with the style would fail
procedure TOverlayToggle.CreateWnd;
begin
  inherited;
  SetWindowLong(Handle, GWL_EXSTYLE, GetWindowLong(Handle, GWL_EXSTYLE) or WS_EX_LAYERED);
  ApplyAlpha;
end;

{ The mouse }

function TOverlayToggle.ItemAt(X: Integer): Integer;
begin
  Result := EnsureRange(X div ItemWidth, 0, FItems.Count - 1);
end;

procedure TOverlayToggle.SetHot(Value: Integer);
begin
  if Value = FHot then exit;
  FHot := Value;
  FFade.Enabled := FAlpha <> TargetAlpha;
  Invalidate;
end;

procedure TOverlayToggle.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  SetHot(ItemAt(X));
end;

procedure TOverlayToggle.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  SetHot(-1);
end;

procedure TOverlayToggle.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if (Button <> mbLeft) or (ItemAt(X) = FItemIndex) or not ItemEnabled[ItemAt(X)] then exit;
  ItemIndex := ItemAt(X);
  if Assigned(FOnChange) then FOnChange(Self);
end;

{ Painting }

procedure TOverlayToggle.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure TOverlayToggle.DrawItem(Index: Integer);
const
  TextColors: array[boolean] of TColor = (clGrayText, clWindowText);
var
  R: TRect;
begin
  R := Bounds(Index * ItemWidth, 0, ItemWidth + 1, ItemHeight);
  Canvas.Brush.Color := clWindow;
  if (Index = FItemIndex) or (Index = FHot) and ItemEnabled[Index] then
    begin
      Accent(Canvas.Handle, R, Index = FItemIndex);
      Canvas.Brush.Style := bsClear;
    end;
  // Only the chosen one has the accent box's border
  if Index <> FItemIndex then
    begin
      Canvas.Pen.Color := clBtnShadow;
      Canvas.Rectangle(R.Left, R.Top, R.Right, R.Bottom);
    end;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := TextColors[ItemEnabled[Index]];
  Windows.DrawText(Canvas.Handle, PChar(FItems[Index]), Length(FItems[Index]), R,
    DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
end;

// The chosen one last: the lines it shares with its neighbours are its own
procedure TOverlayToggle.Paint;
var
  i: Integer;
begin
  Canvas.Font := Font;
  for i := 0 to FItems.Count - 1 do
    if i <> FItemIndex then DrawItem(i);
  if FItems.Count > 0 then DrawItem(FItemIndex);
end;

end.
