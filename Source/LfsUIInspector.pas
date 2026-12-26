unit LfsUIInspector;

{$INCLUDE .\LfsDefines.inc}

// The properties of the elements selected in a layout (Layout: the screen edited of Project), or of that screen with
// none selected, in the manner of the Delphi
// object inspector: in categories that a click opens and closes, names on the left and values on
// the right of a splitter that the mouse moves. The element's kind is not shown.
// - The selected row has its editor: typed values (numbers, texts) in an edit box that apply on
//   Enter, on leaving the row or the box, and go back on Esc; a row taken (a click, a drag, the
//   arrow keys) has its value selected in the box. True / false is a check box that a
//   click toggles; list values (colour with its swatch, align, background) from a drop-down list
//   (the arrow button, Alt+Down, Enter or Space), and a double click on them takes the next one;
//   long texts also in a dialog (the ... button or Ctrl+Enter); the click and type handlers, with
//   OnSuggest, also from a drop-down of the values it gives (the arrow button or Alt+Down), and with OnHandler a double
//   click on them (or Ctrl+Enter) goes to the function they call.
// - A drag over the rows moves the selection along with the mouse, and past the top or the bottom
//   scrolls them; the wheel and the scroll bar scroll them too.
// - With several elements selected a value they share is shown ("mixed" otherwise) and a value
//   set goes to each of them. Each change is one undo step.
// - A selected group stands for its elements, but for the position: Left and Top move the group,
//   Width and Height resize it (its elements follow by their anchors), and its elements' anchors
//   are shown and set. A panel resized has its elements follow by their anchors too
//   (TLfsUIElement.Resize).
// - With no element selected, and a TLfsUIProject as Project, the rows are the edited screen's
//   (ShownScreen): its name, kind, command and AutoShow, set on the screen (no undo step: they are the
//   project's, not the layout's) with OnScreenChange after. No two screens take the same name or
//   command (TLfsUIScreenItems.CheckSettings). Each of the two sets of rows keeps its selected row.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, StdCtrls, ExtCtrls, Math,
  LfsTypes, LfsClock, LfsUI, LfsUILayout, LfsUIProject, LfsDialogs;

const
  WM_OPENHANDLER = WM_USER + 1; // to the inspector itself: OnHandler, once the click or the key is done with

type
  TLfsUIProperty = (upID, upLeft, upTop, upWidth, upHeight, upAnchorLeft, upAnchorTop,
    upAnchorRight, upAnchorBottom, upText, upColor, upAlign, upBackground, upClickable,
    upMaxChars, upInitText, upCaption, upAlwaysOn, upOnClick, upOnType,
    upScreenName, upScreenKind, upScreenCommand, upScreenAutoShow);
  TLfsUICategory = (ucElement, ucPosition, ucAppearance, ucBehaviour, ucEvents, ucScreen);
  TLfsUICategories = set of TLfsUICategory;

  // A row: a category, or a property in it
  TLfsUIInspectorRow = record
    IsCategory: boolean;
    Category: TLfsUICategory;
    Prop: TLfsUIProperty;
  end;

  // The values a property's drop-down offers (the click and type handlers): Items, empty for
  // none; any other can be typed
  TLfsUISuggestEvent = procedure(Sender: TObject; Prop: TLfsUIProperty; Items: TStrings) of object;

  // The screen shown got another name
  TLfsUIRenameEvent = procedure(Sender: TObject; const OldName, NewName: string) of object;

  // The click or type handler double clicked: Value is its text, which a new one is set by
  TLfsUIHandlerEvent = procedure(Sender: TObject; Prop: TLfsUIProperty; var Value: string) of object;

  // The ellipsis button of a text property: Value is the text to edit; Accept sets it (without
  // a handler LfsUIEditText edits it)
  TLfsUIEditTextEvent = procedure(Sender: TObject; const Name: string; var Value: string;
    var Accept: boolean) of object;


  TLfsUIInspector = class;

  // The drop-down list of a list value: a popup window that takes no focus, its items drawn
  // like the rows (a colour with its swatch), the one under the mouse taken; more than it has room for scroll
  TLfsUIInspectorList = class(TCustomControl)
  private
    FInspector: TLfsUIInspector;
    FItems: TStringList;
    FItemIndex: Integer;
    FItemHeight: Integer;
    FTopIndex: Integer;
    FSwatches: boolean;
    procedure SetItemIndex(const Value: Integer);
    procedure SetTopIndex(Value: Integer);
    function VisibleItems: Integer;
    procedure WMMouseActivate(var Message: TWMMouseActivate); message WM_MOUSEACTIVATE;
    procedure WMVScroll(var Message: TWMVScroll); message WM_VSCROLL;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure Paint; override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function ItemAt(Y: Integer): Integer;
    property Items: TStringList read FItems;
    property ItemIndex: Integer read FItemIndex write SetItemIndex;
    // The first item shown
    property TopIndex: Integer read FTopIndex write SetTopIndex;
  end;
  TLfsUIInspectorDrag = (idNone, idRows, idSplit);

  TLfsUIInspector = class(TLfsUILayoutControl)
  private
    FRows: array of TLfsUIInspectorRow;
    FCollapsed: TLfsUICategories;
    FDownCategory: Integer; // the category row pressed: a click on it opens or closes it
    FValues: array[TLfsUIProperty] of string;
    FMixed: array[TLfsUIProperty] of boolean;
    FHasRows: boolean; // elements selected, or a screen shown
    FScreenRows: boolean; // the rows are the screen's (ucScreen), else the elements'
    FModeRow: array[boolean] of Integer; // the selected row of each set of rows (FScreenRows)
    FMemberCount: Integer; // elements the properties but the position go to
    FTargets: TList; // filled by Targets
    FRowHeight: Integer;
    FTopRow: Integer;
    FRow: Integer; // the selected row
    FHoverRow: Integer; // the row under the mouse, -1 for none
    FSplit: Integer; // width of the name column, pixels
    FSplitMoved: boolean; // set by the user: kept on resizing
    FDrag: TLfsUIInspectorDrag;
    FDragY: Integer; // the mouse while it drags past the top or the bottom
    FScrollTimer: TLfsTimer;
    FEditor: TEdit;
    FEditorProp: Integer; // the property in the editor, -1 for none
    FEditorWndProc: TWndMethod;
    FList: TLfsUIInspectorList;
    FListOpen: boolean;
    FOnEditText: TLfsUIEditTextEvent;
    FOnSuggest: TLfsUISuggestEvent;
    FOnHandler: TLfsUIHandlerEvent;
    FRowClicked: DWORD; // when a click took the row in the editor (GetTickCount): the next one is a double click's
    FOnScreenChange: TNotifyEvent;
    FOnScreenRename: TLfsUIRenameEvent;
    procedure SetCollapsed(const Value: TLfsUICategories);
    procedure ToggleCategory(Category: TLfsUICategory);
    procedure BuildRows;
    function RowCount: Integer;
    function VisibleRows: Integer;
    function RowProp(Index: Integer; out Prop: TLfsUIProperty): boolean;
    function RowAt(Y: Integer): Integer;
    function RowRect(Index: Integer): TRect;
    function ButtonRect(Index: Integer): TRect;
    function CheckRect(Index: Integer): TRect;
    function ValueRect(Index: Integer): TRect;
    function HasButton(Index: Integer): boolean;
    function ReadOnly(Prop: TLfsUIProperty): boolean;
    function Targets(Prop: TLfsUIProperty): TList;
    function ValueText(Prop: TLfsUIProperty): string;
    function RowColor(Index: Integer): TColor;
    function HasFocus: boolean;
    procedure SelectRow(Index: Integer);
    procedure ActivateRow(Index: Integer);
    procedure MoveRow(Delta: Integer);
    procedure MakeVisible(Index: Integer);
    procedure ScrollTo(Top: Integer);
    procedure UpdateScrollBar;
    procedure UpdateEditor;
    procedure ApplyEditor;
    procedure FocusEditor;
    procedure SetScreenValue(Prop: TLfsUIProperty; const Value: string);
    procedure Toggle(Prop: TLfsUIProperty);
    procedure NextValue(Prop: TLfsUIProperty);
    procedure DropDown;
    procedure CloseList(Accept: boolean);
    procedure UseButton;
    procedure DrawRow(Index: Integer);
    procedure DrawValue(Index: Integer; Prop: TLfsUIProperty; R: TRect);
    procedure DrawCell(const Text: string; R: TRect; TextColor: TColor; Bold: boolean = false);
    procedure ScrollTimer(Sender: TObject);
    procedure EditorKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure EditorKeyPress(Sender: TObject; var Key: Char);
    procedure EditorEnter(Sender: TObject);
    procedure UpdateView;
    procedure EditorExit(Sender: TObject);
    procedure EditorWndProc(var Message: TMessage);
    function AskHandler(Index: Integer): boolean;
    procedure WMOpenHandler(var Message: TMessage); message WM_OPENHANDLER;
    procedure WMGetDlgCode(var Message: TWMGetDlgCode); message WM_GETDLGCODE;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
    procedure WMVScroll(var Message: TWMVScroll); message WM_VSCROLL;
    procedure WMKillFocus(var Message: TWMKillFocus); message WM_KILLFOCUS;
    procedure CMCancelMode(var Message: TCMCancelMode); message CM_CANCELMODE;
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure CMWantSpecialKey(var Message: TCMWantSpecialKey); message CM_WANTSPECIALKEY;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure LayoutChanged; override;
    procedure CreateWnd; override;
    procedure Paint; override;
    procedure Resize; override;
    procedure DoEnter; override;
    procedure DoExit; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyPress(var Key: Char); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    function DoMouseWheel(Shift: TShiftState; WheelDelta: Integer; MousePos: TPoint): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Shows the properties of the selection again
    procedure Reload;
    // Sets the property of every selected element; an invalid value raises an exception
    procedure SetValue(Prop: TLfsUIProperty; const Value: string);
    // Edits a text property with OnEditText, or LfsUIEditText without a handler
    procedure EditText(Prop: TLfsUIProperty);
    // The screen whose properties are shown: Project's edited screen while no element is
    // selected; nil for none
    function ShownScreen: TLfsUIScreen;
  published
    // The project whose edited screen's layout is shown
    property Project;
    // The categories shown closed
    property Collapsed: TLfsUICategories read FCollapsed write SetCollapsed default [];
    property OnEditText: TLfsUIEditTextEvent read FOnEditText write FOnEditText;
    // Click handler and Type handler: a drop-down of these values beside the edit box
    property OnSuggest: TLfsUISuggestEvent read FOnSuggest write FOnSuggest;
    // Click handler or Type handler double clicked, or Ctrl+Enter on it (not while the elements selected differ in it)
    property OnHandler: TLfsUIHandlerEvent read FOnHandler write FOnHandler;
    // A property of the screen shown (ShownScreen) was set
    property OnScreenChange: TNotifyEvent read FOnScreenChange write FOnScreenChange;
    // Its name was: what names it still has the old one
    property OnScreenRename: TLfsUIRenameEvent read FOnScreenRename write FOnScreenRename;
    property Align;
    property Anchors;
    property BorderStyle;
    property Color default clWindow;
    property Ctl3D;
    property ParentCtl3D;
    property Constraints;
    property Enabled;
    property Font;
    property ParentColor default false;
    property ParentFont;
    property PopupMenu;
    property TabOrder;
    property TabStop default true;
    property Visible;
    property OnEnter;
    property OnExit;
  end;


const
  LfsUICategoryNames: array[TLfsUICategory] of string = ('Element', 'Position', 'Appearance',
    'Behaviour', 'Events', 'Screen');

// A one line text (LFS shows one) in a dialog over the main window; true when it was changed
// with OK
function LfsUIEditText(const Title: string; var Value: string): boolean;

implementation

type
  // peSuggest: a text, with a drop-down of the values OnSuggest gives
  TPropertyEditor = (peNumber, peText, peLongText, pePick, peBool, peSuggest);

const
  PropertyNames: array[TLfsUIProperty] of string = ('ID', 'Left', 'Top', 'Width',
    'Height', 'Anchor left', 'Anchor top', 'Anchor right', 'Anchor bottom', 'Text', 'Color',
    'Align', 'Background', 'Clickable', 'Max chars', 'Init text', 'Caption', 'Always on',
    'OnClick', 'OnType', 'Name', 'Kind', 'Command', 'Shown at start');
  PropertyEditors: array[TLfsUIProperty] of TPropertyEditor = (peNumber, peNumber,
    peNumber, peNumber, peNumber, peBool, peBool, peBool, peBool, peLongText, pePick, pePick,
    pePick, peBool, peNumber, peBool, peLongText, peBool, peSuggest, peSuggest,
    peText, pePick, peText, peBool);
  PropertyCategories: array[TLfsUIProperty] of TLfsUICategory = (ucElement,
    ucPosition, ucPosition, ucPosition, ucPosition, ucPosition, ucPosition, ucPosition,
    ucPosition, ucAppearance, ucAppearance, ucAppearance, ucAppearance, ucBehaviour,
    ucBehaviour, ucBehaviour, ucBehaviour, ucBehaviour, ucEvents, ucEvents,
    ucScreen, ucScreen, ucScreen, ucScreen);
  // The anchor of each anchor property
  PropertyAnchors: array[upAnchorLeft..upAnchorBottom] of TAnchorKind = (akLeft, akTop,
    akRight, akBottom);
  // The editors typed into, in the edit box
  TypedEditors = [peNumber, peText, peLongText, peSuggest];
  // Of the selected elements and groups themselves; the others go to the elements in the groups
  PositionProperties = [upLeft, upTop, upWidth, upHeight];
  // Of the screen shown (ShownScreen), not of elements
  ScreenProperties = [upScreenName..upScreenAutoShow];
  BoolProperties = [upAnchorLeft..upAnchorBottom, upClickable, upInitText, upAlwaysOn,
    upScreenAutoShow];

  BoolNames: array[boolean] of string = ('false', 'true');
  MixedText = '(mixed)';
  Gutter = 18; // left of the names: the category's arrow
  SplitGrip = 3; // pixels either side of the splitter that move it
  MinColumn = 40;
  ListRows = 8;
  BoxSize = 13; // check box and colour swatch

// Index of a name in a list of names, raising for one that is not there
function NameIndex(const Value: string; const Names: array of string): Integer;
begin
  Result := LfsNameIndex(Value, Names);
  if Result < 0 then raise ELfsUILayout.CreateFmt('''%s'' is not one of the values in the list', [Value]);
end;

// True or false, by its name (any case)
function BoolValue(const Value: string): boolean;
begin
  Result := boolean(NameIndex(Value, BoolNames));
end;

// A fixed value as shown: its first letter upper case (the names are matched in any case)
function Shown(const Name: string): string;
begin
  Result := AnsiUpperCase(Copy(Name, 1, 1)) + Copy(Name, 2, MaxInt);
end;

procedure AddNames(List: TStrings; const Names: array of string);
var
  i: Integer;
begin
  for i := 0 to High(Names) do
    List.Add(Shown(Names[i]));
end;

// The values a list property takes, in order
procedure PickNames(Prop: TLfsUIProperty; List: TStrings);
begin
  List.Clear;
  case Prop of
    upColor: AddNames(List, LfsButtonColorNames);
    upAlign: AddNames(List, LfsButtonAlignNames);
    upBackground: AddNames(List, LfsUIBackgroundNames);
    upScreenKind: AddNames(List, LfsUIScreenKindNames);
  else
    if Prop in BoolProperties then AddNames(List, BoolNames);
  end;
end;

function GetProperty(Element: TLfsUIElement; Prop: TLfsUIProperty): string;
var
  R: TRect;
begin
  R := Element.BoundsRect;
  case Prop of

    upID: Result := IntToStr(Element.ClickID);
    upLeft: Result := IntToStr(R.Left);
    upTop: Result := IntToStr(R.Top);
    upWidth: Result := IntToStr(R.Right - R.Left);
    upHeight: Result := IntToStr(R.Bottom - R.Top);
    upAnchorLeft..upAnchorBottom: Result := BoolNames[PropertyAnchors[Prop] in Element.Anchors];
    upText: Result := Element.Text;
    upColor: Result := LfsButtonColorNames[Element.Color];
    upAlign: Result := LfsButtonAlignNames[Element.Align];
    upBackground: Result := LfsUIBackgroundNames[Element.Background];
    upClickable: Result := BoolNames[Element.Clickable];
    upMaxChars: Result := IntToStr(Element.MaxChars);
    upInitText: Result := BoolNames[Element.InitText];
    upCaption: Result := Element.Caption;
    upAlwaysOn: Result := BoolNames[Element.AlwaysOn];
    upOnClick: Result := Element.OnClickName;
    upOnType: Result := Element.OnTypeName;
  else
    Result := '';
  end;
end;

procedure SetProperty(Layout: TLfsUILayout; Element: TLfsUIElement; Prop: TLfsUIProperty;
  const Value: string);
var
  R: TRect;
  DX, DY: Integer;
  Moving: TList;
begin
  case Prop of
    upID: Layout.SetID(Element, StrToInt(Value));
    upLeft, upTop:
      begin
        DX := 0;
        DY := 0;
        R := Element.BoundsRect;
        if Prop = upLeft then DX := StrToInt(Value) - R.Left else DY := StrToInt(Value) - R.Top;
        Moving := TList.Create;
        try
          Moving.Add(Element);
          Layout.MoveElements(Moving, DX, DY);
        finally
          Moving.Free;
        end;
      end;
    upWidth, upHeight:
      begin
        R := Element.BoundsRect;
        if Prop = upWidth then R.Right := R.Left + StrToInt(Value) else R.Bottom := R.Top + StrToInt(Value);
        Element.Resize(R);
      end;
    upAnchorLeft..upAnchorBottom:
      if BoolValue(Value) then
        Element.Anchors := Element.Anchors + [PropertyAnchors[Prop]]
      else
        Element.Anchors := Element.Anchors - [PropertyAnchors[Prop]];
    upText: Element.Text := Value;
    upColor: Element.Color := TLfsButtonColor(NameIndex(Value, LfsButtonColorNames));
    upAlign: Element.Align := TLfsButtonAlign(NameIndex(Value, LfsButtonAlignNames));
    upBackground: Element.Background := TLfsUIBackground(NameIndex(Value, LfsUIBackgroundNames));
    upClickable: Element.Clickable := BoolValue(Value);
    upMaxChars: Element.MaxChars := StrToInt(Value);
    upInitText: Element.InitText := BoolValue(Value);
    upCaption: Element.Caption := Value;
    upAlwaysOn: Element.AlwaysOn := BoolValue(Value);
    upOnClick: Element.OnClickName := Trim(Value);
    upOnType: Element.OnTypeName := Trim(Value);
  end;
end;

function GetScreenProperty(Screen: TLfsUIScreen; Prop: TLfsUIProperty): string;
begin
  case Prop of
    upScreenName: Result := Screen.Name;
    upScreenKind: Result := LfsUIScreenKindNames[Screen.Kind];
    upScreenCommand: Result := Screen.Command;
    upScreenAutoShow: Result := BoolNames[Screen.AutoShow];
  else
    Result := '';
  end;
end;

// A name or command another screen has is refused
procedure SetScreenProperty(Screen: TLfsUIScreen; Prop: TLfsUIProperty; const Value: string);
begin
  case Prop of
    upScreenName:
      begin
        Screen.Project.Screens.CheckSettings(Screen, Value, Screen.Command);
        Screen.Name := Trim(Value);
      end;
    upScreenKind: Screen.Kind := TLfsUIScreenKind(NameIndex(Value, LfsUIScreenKindNames));
    upScreenCommand:
      begin
        Screen.Project.Screens.CheckSettings(Screen, Screen.Name, Value);
        Screen.Command := Trim(Value);
      end;
    upScreenAutoShow: Screen.AutoShow := BoolValue(Value);
  end;
end;

// A small square with a border: a colour swatch, a button
procedure DrawBox(Canvas: TCanvas; const R: TRect; Fill, Border: TColor);
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Fill;
  Canvas.Pen.Color := Border;
  Canvas.Rectangle(R);
end;

// Text in R on one line, centred down, cut short with an ellipsis (Flags: more DrawText flags)
procedure DrawLine(Canvas: TCanvas; const Text: string; R: TRect; Color: TColor; Flags: UINT = 0);
begin
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Color := Color;
  Windows.DrawText(Canvas.Handle, PChar(Text), Length(Text), R,
    DT_SINGLELINE or DT_VCENTER or DT_NOPREFIX or DT_END_ELLIPSIS or Flags);
end;

// The square of a check box or a swatch from Left, centred down R
function BoxRect(const R: TRect; Left: Integer): TRect;
begin
  Result := Bounds(Left, (R.Top + R.Bottom - BoxSize) div 2, BoxSize, BoxSize);
end;

// A check box: a light grey line round it and Windows' check mark, grey for values that differ
// (Mixed)
procedure DrawCheck(Canvas: TCanvas; R: TRect; Checked, Mixed: boolean);
const
  // Top of each column of the mark, three pixels high, from 3 pixels in
  MarkTops: array[0..6] of Integer = (5, 6, 7, 6, 5, 4, 3);
var
  i: Integer;
begin
  DrawBox(Canvas, R, clWindow, LfsBlendColor(clBtnShadow, clWindow, 0.3));
  if not (Checked or Mixed) then exit;
  if Mixed then Canvas.Brush.Color := clGrayText else Canvas.Brush.Color := clWindowText;
  for i := 0 to High(MarkTops) do
    Canvas.FillRect(Rect(R.Left + 3 + i, R.Top + MarkTops[i], R.Left + 4 + i, R.Top + MarkTops[i] + 3));
end;

// Three dots in the middle of R (the ... of a button)
procedure DrawDots(Canvas: TCanvas; const R: TRect; Color: TColor);
var
  i, X, Y: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  X := (R.Left + R.Right) div 2 - 5;
  Y := (R.Top + R.Bottom) div 2 - 1;
  for i := 0 to 2 do
    Canvas.FillRect(Rect(X + i * 4, Y, X + i * 4 + 2, Y + 2));
end;

// A triangle in R: pointing down (Down), else right
procedure DrawArrow(Canvas: TCanvas; const R: TRect; Down: boolean; Color: TColor);
var
  CX, CY: Integer;
begin
  CX := (R.Left + R.Right) div 2;
  CY := (R.Top + R.Bottom) div 2;
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.Pen.Color := Color;
  if Down then
    Canvas.Polygon([Point(CX - 4, CY - 2), Point(CX + 4, CY - 2), Point(CX, CY + 2)])
  else
    Canvas.Polygon([Point(CX - 2, CY - 4), Point(CX - 2, CY + 4), Point(CX + 2, CY)]);
end;

function LfsUIEditText(const Title: string; var Value: string): boolean;
var
  Form: TForm;
  Memo: TMemo;
begin
  Form := LfsNewDialog(TForm, Title, 340, 140);
  try
    Memo := TMemo(LfsAddControl(Form, TMemo, 8, 8, 324, 91));
    Memo.Anchors := [akLeft, akTop, akRight, akBottom];
    // Enter is OK; LFS shows one line of at most 239 characters
    Memo.WantReturns := false;
    Memo.MaxLength := 239;
    Memo.Text := Value;
    Memo.SelectAll;
    LfsAddDialogButtons(Form, 'OK');
    Form.ActiveControl := Memo;
    Result := Form.ShowModal = mrOk;
    if Result then Value := StringReplace(Memo.Text, #13#10, ' ', [rfReplaceAll]);
  finally
    Form.Free;
  end;
end;

{ TLfsUIInspectorList }

constructor TLfsUIInspectorList.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque];
  FItems := TStringList.Create;
  FItemIndex := -1;
  FItemHeight := 20;
  Color := clWindow;
  DoubleBuffered := true;
end;

destructor TLfsUIInspectorList.Destroy;
begin
  FItems.Free;
  inherited;
end;

// A popup owned by the inspector (Params.WndParent): over the form, in screen coordinates
procedure TLfsUIInspectorList.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style and not WS_CHILD or WS_POPUP or WS_BORDER or WS_VSCROLL;
  Params.ExStyle := WS_EX_TOOLWINDOW;
  Params.WindowClass.Style := CS_SAVEBITS;
end;

// Clicked, it leaves the focus where it is
procedure TLfsUIInspectorList.WMMouseActivate(var Message: TWMMouseActivate);
begin
  Message.Result := MA_NOACTIVATE;
end;

procedure TLfsUIInspectorList.SetItemIndex(const Value: Integer);
begin
  if Value = FItemIndex then exit;
  FItemIndex := Value;
  Invalidate;
  if Value < 0 then exit;
  if Value < FTopIndex then TopIndex := Value
  else if Value >= FTopIndex + VisibleItems then TopIndex := Value - VisibleItems + 1;
end;

function TLfsUIInspectorList.VisibleItems: Integer;
begin
  Result := Max(1, ClientHeight div FItemHeight);
end;

// The scroll bar with it, also for other items or another height
procedure TLfsUIInspectorList.SetTopIndex(Value: Integer);
begin
  FTopIndex := EnsureRange(Value, 0, Max(0, FItems.Count - VisibleItems));
  LfsSetScrollBar(Self, SB_VERT, Max(0, FItems.Count - 1), VisibleItems, FTopIndex);
  Invalidate;
end;

procedure TLfsUIInspectorList.WMVScroll(var Message: TWMVScroll);
begin
  TopIndex := LfsScrollPosition(Self, SB_VERT, Message.ScrollCode, FTopIndex, 1, VisibleItems);
end;

function TLfsUIInspectorList.ItemAt(Y: Integer): Integer;
begin
  Result := FTopIndex + Y div FItemHeight;
  if (Y < 0) or (Result >= FItems.Count) then Result := -1;
end;

procedure TLfsUIInspectorList.Paint;
var
  i: Integer;
  R, Box: TRect;
  TextColor: TColor;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  Canvas.Font := Font;
  for i := FTopIndex to Min(FItems.Count - 1, FTopIndex + VisibleItems) do
    begin
      R := Rect(0, (i - FTopIndex) * FItemHeight, ClientWidth, (i - FTopIndex + 1) * FItemHeight);
      if i = FItemIndex then
        begin
          Canvas.Brush.Style := bsSolid;
          Canvas.Brush.Color := clHighlight;
          Canvas.FillRect(R);
          TextColor := clHighlightText;
        end
      else
        TextColor := clWindowText;
      Inc(R.Left, 6);
      if FSwatches then
        begin
          Box := BoxRect(R, R.Left);
          DrawBox(Canvas, Box, LfsButtonColors[TLfsButtonColor(i)], clBtnShadow);
          R.Left := Box.Right + 6;
        end;
      DrawLine(Canvas, FItems[i], R, TextColor);
    end;
end;

procedure TLfsUIInspectorList.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  i: Integer;
begin
  inherited;
  i := ItemAt(Y);
  if i >= 0 then ItemIndex := i;
end;

procedure TLfsUIInspectorList.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button = mbLeft then FInspector.CloseList(ItemAt(Y) >= 0);
end;
{ TLfsUIInspector }

constructor TLfsUIInspector.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque];
  Width := 220;
  Height := 300;
  Color := clWindow;
  ParentColor := false;
  TabStop := true;
  DoubleBuffered := true;
  FRow := 0;
  FHoverRow := -1;
  FDownCategory := -1;
  FEditorProp := -1;
  FRowHeight := 20;
  FScrollTimer := LfsNewTimer(Self, ScrollTimer, 60);
  FEditor := TEdit.Create(Self);
  FEditor.Visible := false;
  FEditor.BorderStyle := bsNone;
  FEditor.AutoSize := false;
  FEditor.ParentColor := false;
  FEditor.Parent := Self;
  FEditor.OnKeyDown := EditorKeyDown;
  FEditor.OnKeyPress := EditorKeyPress;
  FEditor.OnEnter := EditorEnter;
  FEditor.OnExit := EditorExit;
  FEditorWndProc := FEditor.WindowProc;
  FEditor.WindowProc := EditorWndProc;
  FList := TLfsUIInspectorList.Create(Self);
  FList.FInspector := Self;
  FList.Visible := false;
  FList.Parent := Self;
  FTargets := TList.Create;
  BuildRows;
end;

destructor TLfsUIInspector.Destroy;
begin
  FTargets.Free;
  inherited;
end;

procedure TLfsUIInspector.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style or WS_VSCROLL;
end;

procedure TLfsUIInspector.CreateWnd;
begin
  inherited;
  Perform(CM_FONTCHANGED, 0, 0);
  UpdateScrollBar;
end;

// The layout, or its selection, changed
procedure TLfsUIInspector.LayoutChanged;
begin
  Reload;
end;

{ Rows }

procedure TLfsUIInspector.BuildRows;
var
  Category: TLfsUICategory;
  Prop: TLfsUIProperty;

  procedure Add(IsCategory: boolean; Prop: TLfsUIProperty);
  begin
    SetLength(FRows, Length(FRows) + 1);
    FRows[High(FRows)].IsCategory := IsCategory;
    FRows[High(FRows)].Category := Category;
    FRows[High(FRows)].Prop := Prop;
  end;

begin
  FRows := nil;
  for Category := Low(TLfsUICategory) to High(TLfsUICategory) do
    begin
      // The screen's category, or the elements' ones
      if (Category = ucScreen) <> FScreenRows then continue;
      Add(true, Low(TLfsUIProperty));
      if not (Category in FCollapsed) then
        for Prop := Low(TLfsUIProperty) to High(TLfsUIProperty) do
          if PropertyCategories[Prop] = Category then
            Add(false, Prop);
    end;
end;

function TLfsUIInspector.RowCount: Integer;
begin
  if FHasRows then Result := Length(FRows) else Result := 0;
end;

function TLfsUIInspector.VisibleRows: Integer;
begin
  Result := Max(1, ClientHeight div FRowHeight);
end;

function TLfsUIInspector.RowProp(Index: Integer; out Prop: TLfsUIProperty): boolean;
begin
  Result := (Index >= 0) and (Index < RowCount) and not FRows[Index].IsCategory;
  if Result then Prop := FRows[Index].Prop;
end;

function TLfsUIInspector.RowAt(Y: Integer): Integer;
begin
  Result := -1;
  if Y < 0 then exit;
  Result := FTopRow + Y div FRowHeight;
  if Result >= RowCount then Result := -1;
end;

// A row above its line (the last pixel of its height): what is in it is centred in this
function TLfsUIInspector.RowRect(Index: Integer): TRect;
begin
  Result := Rect(0, (Index - FTopRow) * FRowHeight, ClientWidth, (Index - FTopRow + 1) * FRowHeight - 1);
end;

// The drop-down or ... button of the selected row
function TLfsUIInspector.HasButton(Index: Integer): boolean;
var
  Prop: TLfsUIProperty;
begin
  Result := (Index = FRow) and RowProp(Index, Prop) and not ReadOnly(Prop) and
    ((PropertyEditors[Prop] in [pePick, peLongText]) or (PropertyEditors[Prop] = peSuggest) and Assigned(FOnSuggest));
end;

function TLfsUIInspector.ButtonRect(Index: Integer): TRect;
begin
  Result := RowRect(Index);
  Result.Left := Result.Right - FRowHeight;
end;

function TLfsUIInspector.CheckRect(Index: Integer): TRect;
var
  R: TRect;
begin
  R := RowRect(Index);
  Result := BoxRect(R, FSplit + 6);
end;

// Where the value's text goes
function TLfsUIInspector.ValueRect(Index: Integer): TRect;
begin
  Result := RowRect(Index);
  Result.Left := FSplit + 6;
  if HasButton(Index) then Result.Right := Result.Right - FRowHeight - 2 else Dec(Result.Right, 4);
end;

function TLfsUIInspector.ReadOnly(Prop: TLfsUIProperty): boolean;
begin
  // One ID cannot go to several elements
  Result := (Prop = upID) and (FMemberCount > 1) or Assigned(Project) and Project.ReadOnly;
end;

// The elements a property is shown for and set on, found afresh on each call (the list is the
// inspector's)
function TLfsUIInspector.Targets(Prop: TLfsUIProperty): TList;
var
  i: Integer;
begin
  Result := FTargets;
  Result.Clear;
  if (Layout = nil) or (Prop in ScreenProperties) then exit;
  if Prop in PositionProperties then
    for i := 0 to Layout.SelectedCount - 1 do
      Result.Add(Layout.Selected[i])
  else
    Layout.GetSelectedMembers(Result);
end;

// The value as shown; the fixed ones (lists, true / false) with their first letter upper case
function TLfsUIInspector.ValueText(Prop: TLfsUIProperty): string;
begin
  if FMixed[Prop] then
    Result := MixedText
  else if PropertyEditors[Prop] in [pePick, peBool] then
    Result := Shown(FValues[Prop])
  else
    Result := FValues[Prop];
end;

function TLfsUIInspector.HasFocus: boolean;
begin
  Result := Focused or FEditor.Focused;
end;

// The row's background (the selected row's value side too: its editor stays readable)
function TLfsUIInspector.RowColor(Index: Integer): TColor;
begin
  if FRows[Index].IsCategory then
    Result := LfsBlendColor(Color, clBtnFace, 0.85)
  else if (Index = FHoverRow) and (Index <> FRow) then
    Result := LfsBlendColor(Color, clHighlight, 0.08)
  else
    Result := Color;
end;

procedure TLfsUIInspector.SetCollapsed(const Value: TLfsUICategories);
var
  Old: TLfsUIInspectorRow;
  i: Integer;
begin
  if Value = FCollapsed then exit;
  CloseList(false);
  ApplyEditor;
  // The row selected stays selected, or its category when it is closed
  if (FRow >= 0) and (FRow < Length(FRows)) then Old := FRows[FRow] else Old.IsCategory := true;
  FCollapsed := Value;
  BuildRows;
  FRow := 0;
  for i := 0 to High(FRows) do
    if (FRows[i].Category = Old.Category) and (FRows[i].IsCategory or
      (not Old.IsCategory and (FRows[i].Prop = Old.Prop))) then FRow := i;
  ScrollTo(FTopRow);
  MakeVisible(FRow);
  UpdateView;
end;

procedure TLfsUIInspector.ToggleCategory(Category: TLfsUICategory);
begin
  if Category in FCollapsed then
    Collapsed := FCollapsed - [Category]
  else
    Collapsed := FCollapsed + [Category];
end;

{ Values }

function TLfsUIInspector.ShownScreen: TLfsUIScreen;
begin
  if (Project is TLfsUIProject) and Assigned(Layout) and (Layout.SelectedCount = 0) then
    Result := TLfsUIProject(Project).Edited
  else
    Result := nil;
end;

procedure TLfsUIInspector.Reload;
var
  Prop: TLfsUIProperty;
  i: Integer;
  List: TList;
  Shown: TLfsUIScreen;
  Switched: boolean;
begin
  Shown := ShownScreen;
  // The other set of rows: each keeps its selected row
  Switched := Assigned(Shown) <> FScreenRows;
  if Switched then
    begin
      CloseList(false);
      FModeRow[FScreenRows] := FRow;
      FScreenRows := Assigned(Shown);
      BuildRows;
      FRow := FModeRow[FScreenRows];
    end;
  FHasRows := Assigned(Shown) or Assigned(Layout) and (Layout.SelectedCount > 0);
  FMemberCount := Targets(upText).Count;
  for Prop := Low(TLfsUIProperty) to High(TLfsUIProperty) do
    begin
      FValues[Prop] := '';
      FMixed[Prop] := false;
      if Prop in ScreenProperties then
        begin
          if Assigned(Shown) then FValues[Prop] := GetScreenProperty(Shown, Prop);
          continue;
        end;
      List := Targets(Prop);
      if List.Count = 0 then continue;
      FValues[Prop] := GetProperty(List[0], Prop);
      for i := 1 to List.Count - 1 do
        if GetProperty(List[i], Prop) <> FValues[Prop] then
          begin
            FMixed[Prop] := true;
            FValues[Prop] := '';
            break;
          end;
    end;
  if not FHasRows then CloseList(false);
  FRow := EnsureRange(FRow, 0, Max(0, Length(FRows) - 1));
  ScrollTo(FTopRow);
  if Switched then MakeVisible(FRow);
  UpdateScrollBar;
  UpdateView;
end;

// On the screen shown, which no undo step records: shown again here (no layout change tells the views), and
// OnScreenChange when the value changed
procedure TLfsUIInspector.SetScreenValue(Prop: TLfsUIProperty; const Value: string);
var
  Shown: TLfsUIScreen;
  Old: string;
begin
  Shown := ShownScreen;
  if Shown = nil then exit;
  Old := GetScreenProperty(Shown, Prop);
  try
    SetScreenProperty(Shown, Prop, Value);
  finally
    if (GetScreenProperty(Shown, Prop) <> Old) and Assigned(FOnScreenChange) then FOnScreenChange(Self);
    if (Prop = upScreenName) and (Shown.Name <> Old) and Assigned(FOnScreenRename) then
      FOnScreenRename(Self, Old, Shown.Name);
    Reload;
  end;
end;

procedure TLfsUIInspector.SetValue(Prop: TLfsUIProperty; const Value: string);
var
  i: Integer;
  List: TList;
begin
  if ReadOnly(Prop) then exit;
  if Prop in ScreenProperties then
    begin
      SetScreenValue(Prop, Value);
      exit;
    end;
  if Layout = nil then exit;
  Layout.BeginUpdate;
  try
    List := Targets(Prop);
    for i := 0 to List.Count - 1 do
      SetProperty(Layout, List[i], Prop, Value);
  finally
    Layout.EndUpdate;
  end;
end;

procedure TLfsUIInspector.EditText(Prop: TLfsUIProperty);
var
  List: TList;
  Value: string;
  Accept: boolean;
begin
  if ReadOnly(Prop) then exit;
  ApplyEditor;
  List := Targets(Prop);
  if List.Count = 0 then exit;
  Value := GetProperty(List[0], Prop);
  if Assigned(FOnEditText) then
    begin
      Accept := false;
      FOnEditText(Self, PropertyNames[Prop], Value, Accept);
    end
  else
    Accept := LfsUIEditText(PropertyNames[Prop], Value);
  if Accept then
    try
      SetValue(Prop, Value);
    finally
      Reload;
    end;
end;

// True and false the other way round (mixed: true)
procedure TLfsUIInspector.Toggle(Prop: TLfsUIProperty);
begin
  if ReadOnly(Prop) then exit;
  SetValue(Prop, BoolNames[FMixed[Prop] or (FValues[Prop] <> BoolNames[true])]);
end;

// The next value of a list (mixed: the first)
procedure TLfsUIInspector.NextValue(Prop: TLfsUIProperty);
var
  Names: TStringList;
  i: Integer;
begin
  if ReadOnly(Prop) then exit;
  Names := TStringList.Create;
  try
    PickNames(Prop, Names);
    i := Names.IndexOf(ValueText(Prop));
    SetValue(Prop, Names[(i + 1) mod Names.Count]);
  finally
    Names.Free;
  end;
end;

{ Selection and scrolling }

procedure TLfsUIInspector.SelectRow(Index: Integer);
begin
  if RowCount = 0 then exit;
  Index := EnsureRange(Index, 0, RowCount - 1);
  if Index <> FRow then
    begin
      CloseList(false);
      // What was typed goes to the row it was typed in
      ApplyEditor;
      FRow := Index;
    end;
  MakeVisible(FRow);
  UpdateView;
end;

// Selected, and its value selected in the edit box (a typed value)
procedure TLfsUIInspector.ActivateRow(Index: Integer);
begin
  SelectRow(Index);
  FocusEditor;
end;

procedure TLfsUIInspector.MoveRow(Delta: Integer);
begin
  ActivateRow(FRow + Delta);
end;

procedure TLfsUIInspector.MakeVisible(Index: Integer);
begin
  if Index < FTopRow then
    ScrollTo(Index)
  else if Index >= FTopRow + VisibleRows then
    ScrollTo(Index - VisibleRows + 1);
end;

procedure TLfsUIInspector.ScrollTo(Top: Integer);
begin
  Top := EnsureRange(Top, 0, Max(0, RowCount - VisibleRows));
  if Top = FTopRow then exit;
  CloseList(false);
  FTopRow := Top;
  UpdateScrollBar;
  UpdateView;
end;

procedure TLfsUIInspector.UpdateScrollBar;
begin
  LfsSetScrollBar(Self, SB_VERT, Max(0, RowCount - 1), VisibleRows, FTopRow);
end;

procedure TLfsUIInspector.WMVScroll(var Message: TWMVScroll);
begin
  ScrollTo(LfsScrollPosition(Self, SB_VERT, Message.ScrollCode, FTopRow, 1, VisibleRows));
end;

function TLfsUIInspector.DoMouseWheel(Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint): Boolean;
begin
  Result := inherited DoMouseWheel(Shift, WheelDelta, MousePos);
  if Result then exit;
  Result := true;
  if FListOpen then FList.TopIndex := FList.TopIndex - WheelDelta * 3 div 120
  else ScrollTo(FTopRow - WheelDelta * 3 div 120);
end;

{ Editor }

// The edit box over the value of the selected row, for a typed value
procedure TLfsUIInspector.UpdateEditor;
var
  Prop: TLfsUIProperty;
  R: TRect;
  TextHeight: Integer;
begin
  if not RowProp(FRow, Prop) or ReadOnly(Prop) or
    not (PropertyEditors[Prop] in TypedEditors) or
    (FRow < FTopRow) or (FRow >= FTopRow + VisibleRows) then
    begin
      if FEditor.Visible then
        begin
          if FEditor.Focused and CanFocus then SetFocus;
          FEditor.Visible := false;
        end;
      FEditorProp := -1;
      exit;
    end;
  if not HandleAllocated then exit;
  // Typing not applied yet stays
  if (Ord(Prop) <> FEditorProp) or not FEditor.Modified then
    begin
      FEditorProp := Ord(Prop);
      FEditor.Text := FValues[Prop];
      FEditor.Modified := false;
      if PropertyEditors[Prop] = peNumber then FEditor.MaxLength := 3 else FEditor.MaxLength := 239;
    end;
  R := ValueRect(FRow);
  Canvas.Font := Font;
  TextHeight := Canvas.TextHeight('Wg');
  FEditor.Color := RowColor(FRow);
  FEditor.Font := Font;
  FEditor.SetBounds(R.Left, (R.Top + R.Bottom - TextHeight) div 2, R.Right - R.Left, TextHeight);
  // No margins: the text stays where the row draws it
  SendMessage(FEditor.Handle, EM_SETMARGINS, EC_LEFTMARGIN or EC_RIGHTMARGIN, 0);
  FEditor.Visible := true;
end;

procedure TLfsUIInspector.ApplyEditor;
begin
  if (FEditorProp < 0) or not FEditor.Visible or not FEditor.Modified then exit;
  try
    SetValue(TLfsUIProperty(FEditorProp), FEditor.Text);
  finally
    // The value as it is now: the one set, or the old one when it was refused
    FEditor.Modified := false;
    Reload;
  end;
end;

procedure TLfsUIInspector.FocusEditor;
begin
  UpdateEditor;
  if FEditor.Visible and FEditor.CanFocus then
    begin
      FEditor.SetFocus;
      FEditor.SelectAll;
    end;
end;

procedure TLfsUIInspector.EditorKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  Prop: TLfsUIProperty;
begin
  // The drop-down of a suggested value: Alt+Down opens it, and while it is open its keys are
  // the list's
  if FListOpen then
    begin
      KeyDown(Key, Shift);
      if Key = 0 then exit;
    end
  else if (Key = VK_DOWN) and (ssAlt in Shift) and HasButton(FRow) then
    begin
      UseButton;
      Key := 0;
      exit;
    end;
  case Key of
    VK_RETURN:
      begin
        if (ssCtrl in Shift) and RowProp(FRow, Prop) and (PropertyEditors[Prop] = peLongText) then
          EditText(Prop)
        else if not ((ssCtrl in Shift) and AskHandler(FRow)) then
          ApplyEditor;
        FEditor.SelectAll;
      end;
    VK_ESCAPE:
      begin
        FEditor.Modified := false;
        UpdateEditor;
        FEditor.SelectAll;
      end;
    VK_UP, VK_DOWN, VK_PRIOR, VK_NEXT:
      begin
        case Key of
          VK_UP: MoveRow(-1);
          VK_DOWN: MoveRow(1);
          VK_PRIOR: MoveRow(-VisibleRows);
          VK_NEXT: MoveRow(VisibleRows);
        end;
        // On along the typed values
        if FEditor.Visible then FEditor.SelectAll else if CanFocus then SetFocus;
      end;
  else
    exit;
  end;
  Key := 0;
end;

// No beep for the keys the editor takes
procedure TLfsUIInspector.EditorKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key = #13) or (Key = #27) then Key := #0;
end;

procedure TLfsUIInspector.EditorEnter(Sender: TObject);
begin
  UpdateView;
end;

// The edit box placed for the row, the rows drawn again
procedure TLfsUIInspector.UpdateView;
begin
  UpdateEditor;
  Invalidate;
end;

procedure TLfsUIInspector.EditorExit(Sender: TObject);
begin
  ApplyEditor;
  UpdateView;
end;


// The wheel over the edit box as over the rows. A handler's double click opens it; Windows tells none when the first
// click was on the row, which put the edit box under the mouse
procedure TLfsUIInspector.EditorWndProc(var Message: TMessage);
begin
  if ((Message.Msg = WM_LBUTTONDBLCLK) or (Message.Msg = WM_LBUTTONDOWN) and (FRowClicked <> 0) and
    (GetTickCount - FRowClicked <= GetDoubleClickTime)) and AskHandler(FRow) then
    begin
      FRowClicked := 0;
      exit;
    end;
  if Message.Msg = WM_MOUSEWHEEL then
    begin
      // As TControl.WMMouseWheel hands it on: the keys as a shift state
      TCMMouseWheel(Message).ShiftState := KeysToShiftState(TWMMouseWheel(Message).Keys);
      MouseWheelHandler(Message);
    end
  else
    FEditorWndProc(Message);
end;

// A double click or Ctrl+Enter on the row: OnHandler soon, when it is a handler's (true)
function TLfsUIInspector.AskHandler(Index: Integer): boolean;
var
  Prop: TLfsUIProperty;
begin
  Result := Assigned(FOnHandler) and RowProp(Index, Prop) and (PropertyEditors[Prop] = peSuggest);
  if Result then PostMessage(Handle, WM_OPENHANDLER, 0, 0);
end;

procedure TLfsUIInspector.WMOpenHandler(var Message: TMessage);
var
  Prop: TLfsUIProperty;
  Value: string;
begin
  // Another row may have been taken meanwhile
  if not RowProp(FRow, Prop) or (PropertyEditors[Prop] <> peSuggest) then exit;
  CloseList(false);
  ApplyEditor;
  if FMixed[Prop] then exit;
  Value := FValues[Prop];
  FOnHandler(Self, Prop, Value);
  if Value <> FValues[Prop] then SetValue(Prop, Value);
end;

{ Drop-down list }

procedure TLfsUIInspector.DropDown;
var
  Prop: TLfsUIProperty;
  R: TRect;
  P: TPoint;
  ListHeight: Integer;
begin
  if not RowProp(FRow, Prop) or ReadOnly(Prop) or not (PropertyEditors[Prop] in [pePick, peSuggest]) then exit;
  ApplyEditor;
  if PropertyEditors[Prop] = peSuggest then
    begin
      FList.Items.Clear;
      if Assigned(FOnSuggest) then FOnSuggest(Self, Prop, FList.Items);
      if FList.Items.Count = 0 then exit;
    end
  else
    PickNames(Prop, FList.Items);
  FList.FSwatches := Prop = upColor;
  R := RowRect(FRow);
  ListHeight := Min(FList.Items.Count, ListRows) * FRowHeight + 2;
  P := ClientToScreen(Point(FSplit, R.Bottom));
  // Above the row when there is no room below it
  if P.Y + ListHeight > Screen.WorkAreaRect.Bottom then
    P := ClientToScreen(Point(FSplit, R.Top - ListHeight));
  SetWindowPos(FList.Handle, HWND_TOP, P.X, P.Y, ClientWidth - FSplit, ListHeight,
    SWP_NOACTIVATE or SWP_SHOWWINDOW);
  // At its height now: the scroll bar, and the value in view
  FList.TopIndex := 0;
  FList.ItemIndex := -1;
  FList.ItemIndex := FList.Items.IndexOf(ValueText(Prop));
  FListOpen := true;
end;

procedure TLfsUIInspector.CloseList(Accept: boolean);
var
  Prop: TLfsUIProperty;
begin
  if not FListOpen then exit;
  FListOpen := false;
  SetWindowPos(FList.Handle, 0, 0, 0, 0, 0, SWP_NOZORDER or SWP_NOMOVE or SWP_NOSIZE or
    SWP_NOACTIVATE or SWP_HIDEWINDOW);
  if Accept and (FList.ItemIndex >= 0) and RowProp(FRow, Prop) then
    SetValue(Prop, FList.Items[FList.ItemIndex]);
end;

// The drop-down or ... button of the selected row
procedure TLfsUIInspector.UseButton;
var
  Prop: TLfsUIProperty;
begin
  if not RowProp(FRow, Prop) then exit;
  if PropertyEditors[Prop] = peLongText then
    EditText(Prop)
  else if FListOpen then
    CloseList(false)
  else
    DropDown;
end;

procedure TLfsUIInspector.CMCancelMode(var Message: TCMCancelMode);
begin
  if Message.Sender <> FList then CloseList(false);
  inherited;
end;

procedure TLfsUIInspector.WMKillFocus(var Message: TWMKillFocus);
begin
  CloseList(false);
  inherited;
  Invalidate;
end;

{ Painting }

procedure TLfsUIInspector.CMFontChanged(var Message: TMessage);
begin
  inherited;
  if not HandleAllocated then exit;
  Canvas.Font := Font;
  // Room round the text, even above and below it (the line is the last pixel)
  FRowHeight := Canvas.TextHeight('Wg') + 9;
  if Odd(FRowHeight - 1 - Canvas.TextHeight('Wg')) then Inc(FRowHeight);
  FList.Font := Font;
  FList.FItemHeight := FRowHeight;
  UpdateScrollBar;
  UpdateView;
end;

procedure TLfsUIInspector.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1;
end;

procedure TLfsUIInspector.DrawCell(const Text: string; R: TRect; TextColor: TColor;
  Bold: boolean = false);
begin
  Canvas.Font := Font;
  if Bold then Canvas.Font.Style := [fsBold];
  DrawLine(Canvas, Text, R, TextColor);
end;

procedure TLfsUIInspector.DrawValue(Index: Integer; Prop: TLfsUIProperty; R: TRect);
var
  TextColor: TColor;
  Box: TRect;
  ID: Integer;
begin
  if ReadOnly(Prop) or FMixed[Prop] then TextColor := clGrayText else TextColor := clWindowText;
  // An ID that a layout shown with this one has (the layout's Reserved): in red
  ID := StrToIntDef(FValues[Prop], -1);
  if (Prop = upID) and not FMixed[Prop] and Assigned(Layout) and (ID in [0..255]) and
    (ID in Layout.Reserved) then TextColor := clRed;
  R := ValueRect(Index);
  case PropertyEditors[Prop] of
    peBool:
      begin
        Box := CheckRect(Index);
        DrawCheck(Canvas, Box, not FMixed[Prop] and (FValues[Prop] = BoolNames[true]), FMixed[Prop]);
        R.Left := Box.Right + 6;
      end;
    pePick:
      if (Prop = upColor) and not FMixed[Prop] then
        begin
          Box := CheckRect(Index);
          DrawBox(Canvas, Box, LfsButtonColors[TLfsButtonColor(NameIndex(FValues[Prop], LfsButtonColorNames))], clBtnShadow);
          R.Left := Box.Right + 6;
        end;
  end;
  // The editor shows a typed value of the selected row
  if not ((Index = FRow) and FEditor.Visible) then DrawCell(ValueText(Prop), R, TextColor);
  if HasButton(Index) then
    begin
      Box := ButtonRect(Index);
      InflateRect(Box, -2, -2);
      DrawBox(Canvas, Box, LfsBlendColor(Color, clBtnFace, 0.9), LfsBlendColor(Color, clBtnShadow, 0.6));
      if PropertyEditors[Prop] = pePick then
        DrawArrow(Canvas, Box, true, clWindowText)
      else
        DrawDots(Canvas, Box, clWindowText);
    end;
end;

procedure TLfsUIInspector.DrawRow(Index: Integer);
var
  R: TRect;
  Row: TLfsUIInspectorRow;
  Prop: TLfsUIProperty;
  LineColor, TextColor: TColor;
begin
  R := RowRect(Index);
  Row := FRows[Index];
  Prop := Row.Prop;
  LineColor := LfsBlendColor(Color, clBtnShadow, 0.3);
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := RowColor(Index);
  Canvas.FillRect(R);
  if Row.IsCategory or not ReadOnly(Prop) then TextColor := clWindowText else TextColor := clGrayText;
  // The selected row's name (all of a category) in the system's selection colours, inactive ones
  // without the focus
  if Index = FRow then
    begin
      if HasFocus then
        begin
          Canvas.Brush.Color := clHighlight;
          TextColor := clHighlightText;
        end
      else
        Canvas.Brush.Color := clBtnFace;
      if Row.IsCategory then
        Canvas.FillRect(R)
      else
        Canvas.FillRect(Rect(R.Left, R.Top, FSplit, R.Bottom));
    end;
  if Row.IsCategory then
    begin
      DrawArrow(Canvas, Rect(0, R.Top, Gutter, R.Bottom), not (Row.Category in FCollapsed), TextColor);
      DrawCell(LfsUICategoryNames[Row.Category], Rect(Gutter, R.Top, R.Right - 4, R.Bottom), TextColor, true);
    end
  else
    begin
      DrawCell(PropertyNames[Prop], Rect(Gutter, R.Top, FSplit - 4, R.Bottom), TextColor);
      Canvas.Pen.Color := LineColor;
      Canvas.MoveTo(FSplit, R.Top);
      Canvas.LineTo(FSplit, R.Bottom);
      DrawValue(Index, Prop, R);
    end;
  Canvas.Pen.Color := LineColor;
  Canvas.MoveTo(R.Left, R.Bottom);
  Canvas.LineTo(R.Right, R.Bottom);
end;

// Nothing selected: empty
procedure TLfsUIInspector.Paint;
var
  i: Integer;
begin
  Canvas.Brush.Style := bsSolid;
  Canvas.Brush.Color := Color;
  Canvas.FillRect(ClientRect);
  for i := FTopRow to Min(RowCount - 1, FTopRow + VisibleRows) do
    DrawRow(i);
end;

procedure TLfsUIInspector.Resize;
begin
  inherited;
  if not FSplitMoved then FSplit := Max(MinColumn, ClientWidth * 2 div 5);
  FSplit := EnsureRange(FSplit, MinColumn, Max(MinColumn, ClientWidth - MinColumn));
  CloseList(false);
  ScrollTo(FTopRow);
  UpdateScrollBar;
  UpdateView;
end;

procedure TLfsUIInspector.DoEnter;
begin
  inherited;
  UpdateView;
end;

procedure TLfsUIInspector.DoExit;
begin
  inherited;
  UpdateView;
end;

{ Keyboard }

procedure TLfsUIInspector.WMGetDlgCode(var Message: TWMGetDlgCode);
begin
  Message.Result := DLGC_WANTARROWS or DLGC_WANTCHARS;
end;

// Enter and Esc for the drop-down list and the rows, rather than the form's buttons
procedure TLfsUIInspector.CMWantSpecialKey(var Message: TCMWantSpecialKey);
begin
  if (Message.CharCode = VK_RETURN) and (RowCount > 0) or
    (Message.CharCode = VK_ESCAPE) and FListOpen then
    Message.Result := 1
  else
    inherited;
end;

procedure TLfsUIInspector.KeyDown(var Key: Word; Shift: TShiftState);
var
  Prop: TLfsUIProperty;
  IsProp: boolean;
begin
  inherited;
  if RowCount = 0 then exit;
  if FListOpen then
    begin
      case Key of
        VK_UP: FList.ItemIndex := Max(0, FList.ItemIndex - 1);
        VK_DOWN: FList.ItemIndex := Min(FList.Items.Count - 1, FList.ItemIndex + 1);
        VK_HOME: FList.ItemIndex := 0;
        VK_END: FList.ItemIndex := FList.Items.Count - 1;
        VK_RETURN: CloseList(true);
        VK_ESCAPE: CloseList(false);
      else
        exit;
      end;
      Key := 0;
      exit;
    end;
  IsProp := RowProp(FRow, Prop);
  case Key of
    VK_UP:
      if ssAlt in Shift then CloseList(false) else MoveRow(-1);
    VK_DOWN:
      if (ssAlt in Shift) and IsProp then UseButton else MoveRow(1);
    VK_PRIOR: MoveRow(-VisibleRows);
    VK_NEXT: MoveRow(VisibleRows);
    VK_HOME: ActivateRow(0);
    VK_END: ActivateRow(RowCount - 1);
    VK_LEFT, VK_SUBTRACT:
      if not (FRows[FRow].Category in FCollapsed) then ToggleCategory(FRows[FRow].Category);
    VK_RIGHT, VK_ADD:
      if FRows[FRow].Category in FCollapsed then ToggleCategory(FRows[FRow].Category);
    VK_F2: FocusEditor;
    VK_RETURN:
      if not IsProp then
        ToggleCategory(FRows[FRow].Category)
      else
        case PropertyEditors[Prop] of
          peBool: Toggle(Prop);
          pePick, peLongText: UseButton;
          peNumber, peText, peSuggest: FocusEditor;
        end;
    // A space on a typed value is typed (KeyPress)
    VK_SPACE:
      if not IsProp then
        ToggleCategory(FRows[FRow].Category)
      else if PropertyEditors[Prop] = peBool then
        Toggle(Prop)
      else if PropertyEditors[Prop] = pePick then
        UseButton
      else
        exit;
  else
    exit;
  end;
  Key := 0;
end;

// Typing on a typed value starts its editor with what is typed
procedure TLfsUIInspector.KeyPress(var Key: Char);
var
  Prop: TLfsUIProperty;
begin
  inherited;
  if (Key < ' ') or not RowProp(FRow, Prop) or ReadOnly(Prop) or
    not (PropertyEditors[Prop] in TypedEditors) then exit;
  UpdateEditor;
  if FEditor.Visible and FEditor.CanFocus then
    begin
      FEditor.SetFocus;
      FEditor.Text := Key;
      FEditor.SelStart := Length(FEditor.Text);
      FEditor.Modified := true;
      Key := #0;
    end;
end;

{ Mouse }

procedure TLfsUIInspector.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
  Prop: TLfsUIProperty;
  OverButton, Changed: boolean;
  Box: TRect;
begin
  inherited;
  FDownCategory := -1;
  OverButton := (FRow >= 0) and HasButton(FRow) and PtInRect(ButtonRect(FRow), Point(X, Y));
  if not OverButton then CloseList(false);
  if not FEditor.Focused and CanFocus then SetFocus;
  if Button <> mbLeft then exit;
  Index := RowAt(Y);
  if Index < 0 then exit;
  // The splitter
  if not FRows[Index].IsCategory and (Abs(X - FSplit) <= SplitGrip) then
    begin
      FDrag := idSplit;
      exit;
    end;
  Changed := Index <> FRow;
  SelectRow(Index);
  if Index <> FRow then exit; // a typed value was refused
  // A drag over the rows; on release the row's value is selected
  FDrag := idRows;
  if FRows[Index].IsCategory then
    begin
      // Opened or closed on release, unless the drag went on; a double click is two clicks
      if not (ssDouble in Shift) then FDownCategory := Index;
      exit;
    end;
  if (X < FSplit) and (ssDouble in Shift) and AskHandler(Index) then
    begin
      FDrag := idNone;
      exit;
    end;
  if (X < FSplit) or not RowProp(Index, Prop) or ReadOnly(Prop) then exit;
  if OverButton or HasButton(Index) and PtInRect(ButtonRect(Index), Point(X, Y)) then
    begin
      FDrag := idNone;
      UseButton;
      exit;
    end;
  Box := CheckRect(Index);
  InflateRect(Box, 3, 3);
  case PropertyEditors[Prop] of
    peBool:
      if (ssDouble in Shift) or PtInRect(Box, Point(X, Y)) then Toggle(Prop);
    pePick:
      if ssDouble in Shift then NextValue(Prop);
    peNumber, peText, peLongText, peSuggest:
      if FEditor.Visible then
        begin
          FDrag := idNone;
          MouseCapture := false;
          // Another row: its value selected; the row being edited: the caret where it was clicked
          if Changed then
            begin
              FocusEditor;
              FRowClicked := GetTickCount;
              exit;
            end;
          FEditor.SetFocus;
          SendMessage(FEditor.Handle, WM_LBUTTONDOWN, MK_LBUTTON,
            MakeLParam(X - FEditor.Left, Y - FEditor.Top));
          SendMessage(FEditor.Handle, WM_LBUTTONUP, 0, MakeLParam(X - FEditor.Left, Y - FEditor.Top));
          if ssDouble in Shift then FEditor.SelectAll;
        end;
  end;
end;

procedure TLfsUIInspector.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
begin
  inherited;
  case FDrag of
    idSplit:
      begin
        FSplit := EnsureRange(X, MinColumn, Max(MinColumn, ClientWidth - MinColumn));
        FSplitMoved := true;
        UpdateView;
      end;
    idRows:
      begin
        // Past the top or the bottom the rows scroll (ScrollTimer)
        FDragY := Y;
        FScrollTimer.Enabled := (Y < 0) or (Y >= VisibleRows * FRowHeight);
        Index := RowAt(EnsureRange(Y, 0, VisibleRows * FRowHeight - 1));
        if (Index >= 0) and (Index <> FRow) then SelectRow(Index);
      end;
  else
    begin
      Index := RowAt(Y);
      if Index <> FHoverRow then
        begin
          FHoverRow := Index;
          Invalidate;
        end;
      if (Index >= 0) and not FRows[Index].IsCategory and (Abs(X - FSplit) <= SplitGrip) then
        Cursor := crHSplit
      else
        Cursor := crDefault;
    end;
  end;
end;

procedure TLfsUIInspector.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Rows: boolean;
  Index: Integer;
begin
  inherited;
  Rows := FDrag = idRows;
  Index := FDownCategory;
  FDownCategory := -1;
  FDrag := idNone;
  FScrollTimer.Enabled := false;
  // A category clicked opens or closes; the row taken by a click or a drag has its value selected
  if (Index >= 0) and (Index = FRow) and (RowAt(Y) = Index) then
    ToggleCategory(FRows[Index].Category)
  else if Rows then
    FocusEditor;
end;

// The farther past the edge, the faster
procedure TLfsUIInspector.ScrollTimer(Sender: TObject);
var
  Distance: Integer;
begin
  if FDrag <> idRows then
    begin
      FScrollTimer.Enabled := false;
      exit;
    end;
  if FDragY < 0 then
    Distance := FDragY
  else
    Distance := FDragY - VisibleRows * FRowHeight + 1;
  MoveRow(Sign(Distance) * (1 + Abs(Distance) div FRowHeight));
end;

procedure TLfsUIInspector.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  if FHoverRow >= 0 then
    begin
      FHoverRow := -1;
      Invalidate;
    end;
end;

end.
