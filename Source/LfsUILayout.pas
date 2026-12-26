unit LfsUILayout;

{$INCLUDE .\LfsDefines.inc}

// A button layout (each screen's of a TLfsUIProject): a tree of elements (LFS buttons) placed in
// LFS units, with groups of elements that the design surface selects and moves together, the
// selection, and the undo history as XML snapshots of the whole layout. Views show and edit it:
// TLfsUIDesigner, TLfsUIInspector, TLfsUITreeView, each through a TLfsUILayoutLink that follows a
// TLfsUILayoutSource (their Project: the layout of the screen edited).
//
// Every change of the elements is made between BeginUpdate and EndUpdate. The outermost
// EndUpdate compares the layout with the one before: when it differs it records the undo step
// and tells the views (their TLfsUILayoutLink) and OnChange of the change. Selection changes are told too
// (once, at the end of an update).

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Math, Variants, Clipbrd, XMLIntf, XMLDoc, InSim, LfsTypes,
  LfsUI;

const
  LfsUIUndoLevels = 100;

type
  ELfsUILayout = class(Exception);

  // A panel holds other elements; button and text are presets of a plain button. A group is no
  // button: it holds elements of one panel that are selected and moved together, and is neither
  // drawn nor sent to LFS (its bounds are those of its elements).
  TLfsUIElementKind = (ekPanel, ekButton, ekText, ekGroup);
  TLfsUIBackground = (bgTransparent, bgLight, bgDark);
  // Alignment of the selection along one axis (AlignSelection): unchanged; the elements'
  // left (top) edges, centres or right (bottom) edges lined up; the group centred in the
  // parent; equal gaps across the parent
  TLfsUIAlignment = (laNone, laStart, laCenter, laEnd, laCenterInParent, laSpaceEvenly);

  TLfsUIElement = class;
  TLfsUILayoutSource = class;

  // An element's bounds, kept to put them back (TLfsUIElement.SaveBounds, RestoreBounds)
  TLfsUIElementBounds = record
    Element: TLfsUIElement;
    Bounds: TRect;
  end;
  TLfsUIElementBoundsArray = array of TLfsUIElementBounds;

  TLfsUIElement = class(TLfsButton)
  private
    FKind: TLfsUIElementKind;
    FParent: TLfsUIElement;
    FChildren: TList;
    FAnchors: TAnchors;
    FOnClickName: string;
    FOnTypeName: string;
    function GetChild(Index: Integer): TLfsUIElement;
    function GetChildCount: Integer;
    function GetBoundsRect: TRect;
    procedure SetBoundsRect(const Value: TRect);
    function GetBackground: TLfsUIBackground;
    procedure SetBackground(const Value: TLfsUIBackground);
    procedure Insert(Child: TLfsUIElement; Index: Integer);
    procedure Remove(Child: TLfsUIElement);
  public
    constructor Create(Kind: TLfsUIElementKind);
    destructor Destroy; override;
    function IsAncestorOf(Element: TLfsUIElement): boolean;
    // The text without colour codes, as in 'Close'; without text the kind, as in '[Panel]'
    function Title: string;
    // The panel the element is in, past its groups (Root for the screen)
    function Panel: TLfsUIElement;
    // The element's place among its parent's children (drawing order)
    function Index: Integer;
    // The area of the element and all its descendants
    function TreeRect: TRect;
    procedure Offset(DX, DY: Integer);
    // Every element inside, in drawing order (a parent before its children); Groups: the
    // groups too
    procedure GetDescendants(List: TList; Groups: boolean = false);
    // Sets the bounds, the elements inside following by their Anchors (and those inside them in
    // turn); a group's elements follow from its bounds to R, the group then has their bounds
    procedure Resize(const R: TRect);
    // The bounds of the element and of the elements inside, and putting them back: a resize made
    // afresh from where it began
    function SaveBounds: TLfsUIElementBoundsArray;
    procedure RestoreBounds(const Saved: TLfsUIElementBoundsArray);
    property Kind: TLfsUIElementKind read FKind;
    property Parent: TLfsUIElement read FParent;
    property Children[Index: Integer]: TLfsUIElement read GetChild;
    property ChildCount: Integer read GetChildCount;
    // Kept within the screen, at least one unit wide and high (zero means a text update to LFS)
    property BoundsRect: TRect read GetBoundsRect write SetBoundsRect;
    // The edges of its panel, or of the group resized, that the element keeps its distance to
    // when that is resized (Resize): with both edges of an axis it stretches, with neither its
    // centre stays where it was in proportion. LfsUIDefaultAnchors (left and top) to begin with;
    // a group's elements have their own.
    property Anchors: TAnchors read FAnchors write FAnchors;
    property Background: TLfsUIBackground read GetBackground write SetBackground;
    // The actions of a click and of a text typed (TLfsUIProject: goto:, set:, the owner's
    // published methods...)
    property OnClickName: string read FOnClickName write FOnClickName;
    property OnTypeName: string read FOnTypeName write FOnTypeName;
  end;

  // A component that others link to (Link), its Clients: told when one goes, which leaves the list
  TLfsUILinkTarget = class(TComponent)
  private
    FClients: TList;
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // Points Target (a field of Client, of a TLfsUILinkTarget class) at Value, Client leaving the
    // clients of the one it had for those of Value
    class procedure Link(Client: TComponent; var Target; Value: TLfsUILinkTarget);
  end;

  // The views' links (TLfsUILayoutLink) are its clients
  TLfsUILayout = class(TLfsUILinkTarget)
  private
    FRoot: TLfsUIElement;
    FSelection: TList;
    FUndo: TStringList;
    FRedo: TStringList;
    FXml: string; // the layout after the last update
    FSaved: string; // the layout last loaded or saved
    FUpdateCount: Integer;
    FSelectionChanged: boolean;
    FOnChange: TNotifyEvent;
    FOnSelectionChange: TNotifyEvent;
    FReserved: TLfsUIClickIDs;
    procedure TellViews(Selection: boolean);
    procedure Notify(Selection: boolean);
    procedure ChangeTopSelection(Command: Integer);
    function GetModified: boolean;
    function GetSelected(Index: Integer): TLfsUIElement;
    function GetSelectedCount: Integer;
    procedure WriteElement(Node: IXMLNode; Element: TLfsUIElement);
    procedure WriteElements(Parent: IXMLNode; Elements: TList);
    function ReadElements(Doc: IXMLDocument; Parent: TLfsUIElement; AvoidReserved: boolean = false): TList;
    procedure SetReserved(const Value: TLfsUIClickIDs);
    // Has the views draw the layout again: its looks changed, not the layout (its Reserved)
    procedure Redraw;
    procedure Restore(const Xml: string; const SelectedKeys: array of Integer; Reset: boolean);
    procedure Step(Back, Forward: TStringList);
    procedure SelectionChanged;
    procedure Unselect(Element: TLfsUIElement);
    procedure Reparent(Element, NewParent: TLfsUIElement);
    procedure PruneGroups;
    procedure Dissolve(Group: TLfsUIElement; Released: TList);
    function SharedParent(Elements: TList): TLfsUIElement;
    function SelectionKey(Element: TLfsUIElement): Integer;
    function KeyElement(Key: Integer): TLfsUIElement;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure BeginUpdate;
    procedure EndUpdate;

    // Elements
    // Every element in drawing order (a parent before its children); Groups: the groups too
    procedure GetElements(List: TList; Groups: boolean = false);
    function Count: Integer;
    function Find(ClickID: Integer): TLfsUIElement;
    // The ClickIDs of the elements
    function UsedIDs: TLfsUIClickIDs;
    // The lowest ClickID no element uses, nor Reserved; -1 when all are
    function FreeID: Integer;
    // The same, an exception when all are in use
    function NeedID: Integer;
    procedure SetID(Element: TLfsUIElement; ClickID: Integer);
    // The IDs of other layouts shown with this one (the screens shown together): new and pasted
    // elements and FreeID leave them out, SetID refuses them, and the views mark the elements
    // that have one (Clashes counts them)
    property Reserved: TLfsUIClickIDs read FReserved write SetReserved;
    function Clashes: Integer;
    // Each element with a Reserved ID gets a free one, as one change; what became of them, 'old=new', added to Changes
    procedure FreeClashes(Changes: TStrings);
    // A new element in the panel around R, its kind's style and the lowest free ClickID
    function Add(Kind: TLfsUIElementKind; R: TRect): TLfsUIElement;
    procedure Delete(Elements: TList);
    // The element drawn on top at the point, never a group; nil for the bare screen
    function ElementAt(const P: TPoint): TLfsUIElement;
    // The panel drawn on top that holds all of R, but none of Moving (or of their
    // descendants); Root when none does
    function ContainerOf(const R: TRect; Moving: TList): TLfsUIElement;
    // Puts each of the elements in the panel around it
    procedure Adopt(Elements: TList);
    // Moves the elements with their children, as far as the screen allows; DX and DY
    // return the distance moved
    procedure MoveBy(Elements: TList; var DX, DY: Integer);
    // MoveBy, then Adopt: each element ends in the panel around it
    procedure MoveElements(Elements: TList; DX, DY: Integer);
    procedure BringToFront(Elements: TList);
    procedure SendToBack(Elements: TList);
    // A new group of the elements without an ancestor among them, which share a parent, in their
    // drawing order, where the first of them was
    function Group(Elements: TList): TLfsUIElement;
    // Takes the groups among the elements away, their elements put in their place; Released
    // returns those elements
    procedure Ungroup(Elements, Released: TList);
    // The screen: holds the top level elements, it is neither saved nor drawn
    property Root: TLfsUIElement read FRoot;

    // Selection
    procedure Select(Element: TLfsUIElement; Extend: boolean = false);
    procedure SelectList(List: TList);
    procedure Toggle(Element: TLfsUIElement);
    procedure SelectAll;
    procedure ClearSelection;
    function IsSelected(Element: TLfsUIElement): boolean;
    // The elements without an ancestor among them (a parent moves its children)
    procedure TopLevel(Elements, List: TList);
    procedure GetTopSelection(List: TList);
    // The selected elements, a selected group standing for the elements in it (and in its groups)
    procedure GetSelectedMembers(List: TList);
    // The element a click on Element selects: its outermost group, short of the groups the
    // selection is in (a group entered with a double click)
    function Selectable(Element: TLfsUIElement): TLfsUIElement;
    property Selected[Index: Integer]: TLfsUIElement read GetSelected;
    property SelectedCount: Integer read GetSelectedCount;
    // '6 elements' with nothing selected, 'button 5: 66, 112  25 x 15' for one element,
    // '3 selected' for several
    function SelectionSummary: string;
    // Each an undo step on the selected elements without a selected parent
    procedure DeleteSelection;
    procedure BringSelectionToFront;
    procedure SendSelectionToBack;
    // Group: the new group is selected; Ungroup: the selected groups' elements are selected
    // with the rest of the selection
    procedure GroupSelection;
    procedure UngroupSelection;
    // Two or more elements of one parent are selected
    function CanGroup: boolean;
    // An element of the kind is selected (ekGroup: Ungroup can work)
    function HasSelected(Kind: TLfsUIElementKind): boolean;
    // Lines the selection up along each axis, in the parent of its first element
    procedure AlignSelection(Horizontal, Vertical: TLfsUIAlignment);

    // Layouts: an <ui> of nested <element>s with type (panel, button, text), the attributes
    // of TLfsButton.WriteXML, onclick, ontype and anchors (when not left and top: the names, comma
    // separated, empty for none), and <group>s around elements; TLfsUI.SendUI shows the buttons
    // (anchors and groups are for the design only)
    // The elements, nil for the whole layout
    function ToXML(Elements: TList = nil): string;
    // The elements of Source (a TLfsUILayout), as a layout read afresh (no undo, not modified)
    procedure Assign(Source: TPersistent); override;
    // Read as a new layout (no undo, not modified)
    procedure LoadFromFile(const FileName: string);
    procedure SaveToFile(const FileName: string);
    // The layout from, or into, the <ui> node under Parent in another document (a screens
    // project): read as a new layout (no undo, not modified; empty without one), written as it
    // is now
    procedure ReadXML(Parent: IXMLNode);
    procedure WriteXML(Parent: IXMLNode);
    // The layout as it is now counts as saved (Modified false): saved within another file
    procedure MarkSaved;
    // Adds the elements of a layout next to those there (new ClickIDs where they are taken)
    // and selects them; false when it has none
    function Paste(const Xml: string): boolean;

    // History
    function CanUndo: boolean;
    function CanRedo: boolean;
    procedure Undo;
    procedure Redo;
    // The layout differs from the one last loaded or saved
    property Modified: boolean read GetModified;
    // The layout as text, as of its last change (ToXML writes it anew)
    property Xml: string read FXml;

    // Clipboard: the selection as a layout, in the layout's own format and as text; Cut
    // deletes it (an undo step). Paste adds the layout on the clipboard (copied here, or layout
    // XML as text) and selects it; false when there is none.
    procedure CopyToClipboard;
    procedure CutToClipboard;
    function PasteFromClipboard: boolean;
    function CanPaste: boolean;

    // The layout changed (an undo step), the selection changed: after the views
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnSelectionChange: TNotifyEvent read FOnSelectionChange write FOnSelectionChange;
  end;

  // Links a view (TLfsUIDesigner, TLfsUIInspector, TLfsUITreeView) to the layout of a source
  // (Source, changing with it): tells it of the changes of the layout and of its selection, and
  // with OnChange of another layout shown
  TLfsUILayoutLink = class(TComponent)
  private
    FLayout: TLfsUILayout;
    FSource: TLfsUILayoutSource;
    FOnChange: TNotifyEvent;
    FOnSelectionChange: TNotifyEvent;
    procedure SetLayout(const Value: TLfsUILayout);
    procedure SetSource(const Value: TLfsUILayoutSource);
  protected
    // Tells the view of a change of the layout, or of its selection
    procedure Changed(Selection: boolean);
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    destructor Destroy; override;
    property Layout: TLfsUILayout read FLayout;
    property Source: TLfsUILayoutSource read FSource write SetSource;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    property OnSelectionChange: TNotifyEvent read FOnSelectionChange write FOnSelectionChange;
  end;

  // A component that gives the views linked to it (their Project; its clients are their links)
  // the layout they show (Layout), and has them show another when it changes (TLfsUIProject: the
  // screen edited)
  TLfsUILayoutSource = class(TLfsUILinkTarget)
  private
    FReadOnly: boolean;
    procedure SetReadOnly(const Value: boolean);
  protected
    function GetLayout: TLfsUILayout; virtual; abstract;
    // The views' links show Layout
    procedure LayoutChanged;
  public
    property Layout: TLfsUILayout read GetLayout;
    // The views show it and select in it, but change nothing (the program's own code can)
    property ReadOnly: boolean read FReadOnly write SetReadOnly;
  end;

  // A control that shows the layout of a source (Project; Layout, read only): told of the changes
  // of the layout, or of another shown (LayoutChanged), and of its selection (SelectionChanged),
  // in a frame (BorderStyle). With Ctl3D the frame is
  // a tree view's: the theme's one pixel line where the program has themes, else sunken; without
  // Ctl3D a black line. The wheel over it goes to it, whichever control has the focus.
  // TLfsUIDesigner and TLfsUIInspector are ones.
  TLfsUILayoutControl = class(TCustomControl)
  private
    FLayoutLink: TLfsUILayoutLink;
    FBorderStyle: TBorderStyle;
    function GetLayout: TLfsUILayout;
    function GetProject: TLfsUILayoutSource;
    procedure SetBorderStyle(const Value: TBorderStyle);
    procedure SetProject(const Value: TLfsUILayoutSource);
    procedure LinkChange(Sender: TObject);
    procedure LinkSelectionChange(Sender: TObject);
    function ThemedFrame: boolean;
    procedure FrameStyles(out Style, ExStyle: DWORD);
    procedure UpdateFrame;
    procedure CMCtl3DChanged(var Message: TMessage); message CM_CTL3DCHANGED;
    procedure WMNCPaint(var Message: TMessage); message WM_NCPAINT;
    procedure WMThemeChanged(var Message: TMessage); message WM_THEMECHANGED;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    // The layout changed, or another was set: drawn again
    procedure LayoutChanged; virtual;
    // The selection changed: as a change of the layout
    procedure SelectionChanged; virtual;
    property BorderStyle: TBorderStyle read FBorderStyle write SetBorderStyle default bsSingle;
    // The source the control takes its layout from (TLfsUIProject: the screen edited)
    property Project: TLfsUILayoutSource read GetProject write SetProject;
  public
    constructor Create(AOwner: TComponent); override;
    procedure MouseWheelHandler(var Message: TMessage); override;
    // The layout shown, the source's
    property Layout: TLfsUILayout read GetLayout;
  end;

const
  LfsUIElementKindNames: array[TLfsUIElementKind] of string = ('panel', 'button', 'text', 'group');
  LfsUIBackgroundNames: array[TLfsUIBackground] of string = ('transparent', 'light', 'dark');
  // How LFS shows a background: its colour and opacity over the scene (measured on its screen)
  LfsUIBackgroundColors: array[TLfsUIBackground] of TColor = (clNone, $00B4B4B4, clBlack);
  LfsUIBackgroundAlpha: array[TLfsUIBackground] of Byte = (0, 173, 65);
  LfsUIAnchorNames: array[TAnchorKind] of string = ('left', 'top', 'right', 'bottom');
  LfsUIDefaultAnchors = [akLeft, akTop];

// The background a button's Style asks for
function LfsUIBackgroundOf(Button: TLfsButton): TLfsUIBackground;

function LfsUIContainsRect(const Outer, Inner: TRect): boolean;

// The line round Control (its window has WS_BORDER) as a list or a tree view has it, over the black one Windows draws: in
// the theme's colour, in clBtnShadow without themes. For its WM_NCPAINT, after the inherited one
procedure LfsPaintFrame(Control: TWinControl);
// A scroll bar (SB_HORZ, SB_VERT) of Control over 0 .. Max, Page of it shown from Pos; hidden when all of it is shown
procedure LfsSetScrollBar(Control: TWinControl; Bar, Max, Page, Pos: Integer);
// Where a scroll bar message (Code) takes Pos: a Line, a Page, the ends or the thumb
function LfsScrollPosition(Control: TWinControl; Bar, Code, Pos, Line, Page: Integer): Integer;

implementation

uses
  Themes, UxTheme;

const
  LayoutTag = 'ui';
  ElementTag = 'element';
  GroupTag = 'group';
  AnchorsAttribute = 'anchors';
  // Size and style of a new element of each kind (a click without dragging)
  DefaultWidth: array[TLfsUIElementKind] of Integer = (60, 30, 40, 0);
  DefaultHeight: array[TLfsUIElementKind] of Integer = (40, 7, 6, 0);
  DefaultStyle: array[TLfsUIElementKind] of Byte = (ISB_DARK, ISB_DARK or ISB_CLICK, ISB_LEFT, 0);
  DefaultText: array[TLfsUIElementKind] of string = ('', 'Button', 'Text', '');
  PasteOffset = 2;

function LfsUIContainsRect(const Outer, Inner: TRect): boolean;
begin
  Result := (Inner.Left >= Outer.Left) and (Inner.Top >= Outer.Top) and
    (Inner.Right <= Outer.Right) and (Inner.Bottom <= Outer.Bottom);
end;

// The kind of a type attribute, a button kind (groups are <group>s); the old builder wrote class
// names (TLfsUIPanel ...)
function KindOf(const TypeName: string): TLfsUIElementKind;
var
  Name: string;
  i: Integer;
begin
  Name := TypeName;
  if SameText(Copy(Name, 1, 6), 'TLfsUI') then System.Delete(Name, 1, 6);
  i := LfsNameIndex(Name, LfsUIElementKindNames);
  if (i >= 0) and (TLfsUIElementKind(i) <> ekGroup) then Result := TLfsUIElementKind(i) else Result := ekButton;
end;

{ TLfsUIElement }

constructor TLfsUIElement.Create(Kind: TLfsUIElementKind);
begin
  inherited Create(false);
  FKind := Kind;
  FChildren := TList.Create;
  FAnchors := LfsUIDefaultAnchors;
end;

destructor TLfsUIElement.Destroy;
begin
  while FChildren.Count > 0 do
    TLfsUIElement(FChildren.Last).Free;
  if Assigned(FParent) then FParent.Remove(Self);
  FChildren.Free;
  inherited;
end;

function TLfsUIElement.GetChild(Index: Integer): TLfsUIElement;
begin
  Result := FChildren[Index];
end;

function TLfsUIElement.GetChildCount: Integer;
begin
  Result := FChildren.Count;
end;

procedure TLfsUIElement.Insert(Child: TLfsUIElement; Index: Integer);
begin
  if Assigned(Child.FParent) then Child.FParent.Remove(Child);
  if (Index < 0) or (Index > FChildren.Count) then Index := FChildren.Count;
  FChildren.Insert(Index, Child);
  Child.FParent := Self;
end;

procedure TLfsUIElement.Remove(Child: TLfsUIElement);
begin
  FChildren.Remove(Child);
  Child.FParent := nil;
end;

function TLfsUIElement.IsAncestorOf(Element: TLfsUIElement): boolean;
begin
  Result := false;
  while Assigned(Element) and not Result do
    begin
      Element := Element.FParent;
      Result := Element = Self;
    end;
end;

function TLfsUIElement.Title: string;
begin
  Result := LfsColorless(Text);
  if Result = '' then
    begin
      Result := LfsUIElementKindNames[Kind];
      Result := '[' + UpperCase(Copy(Result, 1, 1)) + Copy(Result, 2, MaxInt) + ']';
    end;
end;

function TLfsUIElement.Panel: TLfsUIElement;
begin
  Result := FParent;
  while Assigned(Result) and (Result.Kind = ekGroup) do
    Result := Result.FParent;
end;

function TLfsUIElement.Index: Integer;
begin
  Result := FParent.FChildren.IndexOf(Self);
end;

// A group's: the area of its elements (empty for none)
function TLfsUIElement.GetBoundsRect: TRect;
var
  i: Integer;
begin
  if FKind <> ekGroup then
    begin
      Result := Rect(Left, Top, Left + Width, Top + Height);
      exit;
    end;
  Result := Rect(0, 0, 0, 0);
  for i := 0 to ChildCount - 1 do
    if i = 0 then
      Result := Children[i].BoundsRect
    else
      UnionRect(Result, Result, Children[i].BoundsRect);
end;

procedure TLfsUIElement.SetBoundsRect(const Value: TRect);
var
  W, H: Integer;
begin
  W := EnsureRange(Value.Right - Value.Left, 1, LfsUIScreenUnits);
  H := EnsureRange(Value.Bottom - Value.Top, 1, LfsUIScreenUnits);
  Left := EnsureRange(Value.Left, 0, LfsUIScreenUnits - W);
  Top := EnsureRange(Value.Top, 0, LfsUIScreenUnits - H);
  Width := W;
  Height := H;
end;

function TLfsUIElement.TreeRect: TRect;
var
  i: Integer;
begin
  Result := BoundsRect;
  for i := 0 to ChildCount - 1 do
    UnionRect(Result, Result, Children[i].TreeRect);
end;

procedure TLfsUIElement.Offset(DX, DY: Integer);
var
  i: Integer;
begin
  Left := Left + DX;
  Top := Top + DY;
  for i := 0 to ChildCount - 1 do
    Children[i].Offset(DX, DY);
end;

procedure TLfsUIElement.GetDescendants(List: TList; Groups: boolean = false);

  procedure AddTree(Element: TLfsUIElement);
  var
    i: Integer;
  begin
    for i := 0 to Element.ChildCount - 1 do
      begin
        if Groups or (Element.Children[i].Kind <> ekGroup) then List.Add(Element.Children[i]);
        AddTree(Element.Children[i]);
      end;
  end;

begin
  List.Clear;
  AddTree(Self);
end;

// Where an element's span along one axis (Start to Stop) goes when the span of its panel goes
// from OldStart .. OldStop to NewStart .. NewStop, anchored to the start edge, the stop edge, both
// (stretched) or neither (its centre kept in proportion)
procedure FollowSpan(var Start, Stop: Integer; OldStart, OldStop, NewStart, NewStop: Integer;
  AtStart, AtStop: boolean);
var
  Size: Integer;
begin
  Size := Stop - Start;
  if AtStart then Inc(Start, NewStart - OldStart);
  if AtStop then Inc(Stop, NewStop - OldStop);
  if AtStart and not AtStop then
    Stop := Start + Size
  else if AtStop and not AtStart then
    Start := Stop - Size
  else if not AtStart and not AtStop then
    begin
      Start := NewStart + Round(((Start + Stop) / 2 - OldStart) * (NewStop - NewStart) /
        (OldStop - OldStart) - Size / 2);
      Stop := Start + Size;
    end;
end;

procedure TLfsUIElement.Resize(const R: TRect);
var
  Old, New: TRect;

  // The elements in Parent, the groups looked into
  procedure Follow(Parent: TLfsUIElement);
  var
    i: Integer;
    Child: TLfsUIElement;
    C: TRect;
  begin
    for i := 0 to Parent.ChildCount - 1 do
      begin
        Child := Parent.Children[i];
        if Child.Kind = ekGroup then
          begin
            Follow(Child);
            continue;
          end;
        C := Child.BoundsRect;
        FollowSpan(C.Left, C.Right, Old.Left, Old.Right, New.Left, New.Right,
          akLeft in Child.Anchors, akRight in Child.Anchors);
        FollowSpan(C.Top, C.Bottom, Old.Top, Old.Bottom, New.Top, New.Bottom,
          akTop in Child.Anchors, akBottom in Child.Anchors);
        Child.Resize(C);
      end;
  end;

begin
  Old := BoundsRect;
  if FKind = ekGroup then
    New := R
  else
    begin
      BoundsRect := R;
      New := BoundsRect;
    end;
  if EqualRect(Old, New) or IsRectEmpty(Old) then exit;
  Follow(Self);
end;

function TLfsUIElement.SaveBounds: TLfsUIElementBoundsArray;
var
  List: TList;
  i: Integer;
begin
  List := TList.Create;
  try
    GetDescendants(List);
    if FKind <> ekGroup then List.Insert(0, Self);
    SetLength(Result, List.Count);
    for i := 0 to List.Count - 1 do
      begin
        Result[i].Element := List[i];
        Result[i].Bounds := TLfsUIElement(List[i]).BoundsRect;
      end;
  finally
    List.Free;
  end;
end;

procedure TLfsUIElement.RestoreBounds(const Saved: TLfsUIElementBoundsArray);
var
  i: Integer;
begin
  for i := 0 to High(Saved) do
    Saved[i].Element.BoundsRect := Saved[i].Bounds;
end;

// Anchors as written in a layout: their names, comma separated ('' for none)
function AnchorsText(Anchors: TAnchors): string;
var
  Kind: TAnchorKind;
begin
  Result := '';
  for Kind := Low(TAnchorKind) to High(TAnchorKind) do
    if Kind in Anchors then
      begin
        if Result <> '' then Result := Result + ',';
        Result := Result + LfsUIAnchorNames[Kind];
      end;
end;

// The anchors named in a text; other words are passed over
function AnchorsOf(const Text: string): TAnchors;
var
  Names: TStringList;
  i, Kind: Integer;
begin
  Result := [];
  Names := TStringList.Create;
  try
    Names.CommaText := Text;
    for i := 0 to Names.Count - 1 do
      begin
        Kind := LfsNameIndex(Trim(Names[i]), LfsUIAnchorNames);
        if Kind >= 0 then Include(Result, TAnchorKind(Kind));
      end;
  finally
    Names.Free;
  end;
end;

function LfsUIBackgroundOf(Button: TLfsButton): TLfsUIBackground;
begin
  if Button.Dark then
    Result := bgDark
  else if Button.Light then
    Result := bgLight
  else
    Result := bgTransparent;
end;

function TLfsUIElement.GetBackground: TLfsUIBackground;
begin
  Result := LfsUIBackgroundOf(Self);
end;

procedure TLfsUIElement.SetBackground(const Value: TLfsUIBackground);
begin
  Dark := Value = bgDark;
  Light := Value = bgLight;
end;

{ TLfsUILayout }

constructor TLfsUILayout.Create(AOwner: TComponent);
begin
  inherited;
  FRoot := TLfsUIElement.Create(ekPanel);
  FRoot.BoundsRect := Rect(0, 0, LfsUIScreenUnits, LfsUIScreenUnits);
  FSelection := TList.Create;
  FUndo := TStringList.Create;
  FRedo := TStringList.Create;
  FXml := ToXML;
  FSaved := FXml;
end;

destructor TLfsUILayout.Destroy;
begin
  FOnChange := nil;
  FOnSelectionChange := nil;
  FRoot.Free;
  FSelection.Free;
  FUndo.Free;
  FRedo.Free;
  inherited;
end;

// Tells the views of a change of the layout's looks, or of the selection. A copy of the list is
// told: a view may link or unlink views.
procedure TLfsUILayout.TellViews(Selection: boolean);
var
  Links: TList;
  i: Integer;
begin
  Links := TList.Create;
  try
    Links.Assign(FClients);
    for i := 0 to Links.Count - 1 do
      if (FClients.IndexOf(Links[i]) >= 0) and (TObject(Links[i]) is TLfsUILayoutLink) then
        TLfsUILayoutLink(Links[i]).Changed(Selection);
  finally
    Links.Free;
  end;
end;

// Tells the views, then OnChange or OnSelectionChange, of a change of the layout, or of the
// selection
procedure TLfsUILayout.Notify(Selection: boolean);
var
  Event: TNotifyEvent;
begin
  TellViews(Selection);
  if Selection then Event := FOnSelectionChange else Event := FOnChange;
  if Assigned(Event) then Event(Self);
end;

procedure TLfsUILayout.Redraw;
begin
  TellViews(false);
end;


procedure TLfsUILayout.BeginUpdate;
begin
  Inc(FUpdateCount);
end;

procedure TLfsUILayout.EndUpdate;
var
  Xml: string;
begin
  Dec(FUpdateCount);
  if FUpdateCount > 0 then exit;
  PruneGroups;
  Xml := ToXML;
  if Xml <> FXml then
    begin
      FUndo.Add(FXml);
      while FUndo.Count > LfsUIUndoLevels do
        FUndo.Delete(0);
      FRedo.Clear;
      FXml := Xml;
      Notify(false);
    end;
  if FSelectionChanged then SelectionChanged;
end;

procedure TLfsUILayout.GetElements(List: TList; Groups: boolean = false);
begin
  FRoot.GetDescendants(List, Groups);
end;

function TLfsUILayout.Count: Integer;
var
  List: TList;
begin
  List := TList.Create;
  try
    GetElements(List);
    Result := List.Count;
  finally
    List.Free;
  end;
end;

function TLfsUILayout.Find(ClickID: Integer): TLfsUIElement;
var
  List: TList;
  i: Integer;
begin
  Result := nil;
  List := TList.Create;
  try
    GetElements(List);
    for i := 0 to List.Count - 1 do
      if TLfsUIElement(List[i]).ClickID = ClickID then
        begin
          Result := List[i];
          exit;
        end;
  finally
    List.Free;
  end;
end;

function TLfsUILayout.UsedIDs: TLfsUIClickIDs;
var
  List: TList;
  i: Integer;
begin
  Result := [];
  List := TList.Create;
  try
    GetElements(List);
    for i := 0 to List.Count - 1 do
      Include(Result, TLfsUIElement(List[i]).ClickID);
  finally
    List.Free;
  end;
end;

function TLfsUILayout.FreeID: Integer;
begin
  Result := LfsFreeClickID(UsedIDs + FReserved);
end;

function TLfsUILayout.NeedID: Integer;
begin
  Result := FreeID;
  if Result < 0 then raise ELfsUILayout.CreateFmt('All %d button IDs are in use', [CLICKID_MAX + 1]);
end;

procedure TLfsUILayout.SetReserved(const Value: TLfsUIClickIDs);
begin
  if Value = FReserved then exit;
  FReserved := Value;
  Redraw;
end;

function TLfsUILayout.Clashes: Integer;
var
  List: TList;
  i: Integer;
begin
  Result := 0;
  if FReserved = [] then exit;
  List := TList.Create;
  try
    GetElements(List);
    for i := 0 to List.Count - 1 do
      if TLfsUIElement(List[i]).ClickID in FReserved then Inc(Result);
  finally
    List.Free;
  end;
end;

procedure TLfsUILayout.FreeClashes(Changes: TStrings);
var
  List: TList;
  i, ID: Integer;
begin
  List := TList.Create;
  BeginUpdate;
  try
    GetElements(List);
    for i := 0 to List.Count - 1 do
      with TLfsUIElement(List[i]) do
        if ClickID in FReserved then
          begin
            ID := NeedID;
            Changes.Add(Format('%d=%d', [ClickID, ID]));
            ClickID := ID;
          end;
  finally
    EndUpdate;
    List.Free;
  end;
end;

procedure TLfsUILayout.SetID(Element: TLfsUIElement; ClickID: Integer);
var
  Other: TLfsUIElement;
begin
  if (ClickID < 0) or (ClickID > CLICKID_MAX) then
    raise ELfsUILayout.CreateFmt('A button ID is 0 to %d', [CLICKID_MAX]);
  Other := Find(ClickID);
  if Assigned(Other) and (Other <> Element) then
    raise ELfsUILayout.CreateFmt('Another %s has the ID %d', [LfsUIElementKindNames[Other.Kind], ClickID]);
  if (ClickID in FReserved) and (ClickID <> Element.ClickID) then
    raise ELfsUILayout.CreateFmt('The ID %d is used by a screen shown with this one', [ClickID]);
  Element.ClickID := ClickID;
end;

function TLfsUILayout.Add(Kind: TLfsUIElementKind; R: TRect): TLfsUIElement;
var
  ID: Integer;
begin
  ID := NeedID;
  if (R.Right - R.Left < 2) and (R.Bottom - R.Top < 2) then
    R := Bounds(R.Left, R.Top, DefaultWidth[Kind], DefaultHeight[Kind]);
  Result := TLfsUIElement.Create(Kind);
  Result.ClickID := ID;
  Result.BoundsRect := R;
  Result.Style := DefaultStyle[Kind];
  Result.Text := DefaultText[Kind];
  ContainerOf(Result.BoundsRect, nil).Insert(Result, -1);
end;

procedure TLfsUILayout.TopLevel(Elements, List: TList);
var
  i: Integer;
  Element, Ancestor: TLfsUIElement;
begin
  List.Clear;
  for i := 0 to Elements.Count - 1 do
    begin
      Element := Elements[i];
      if Element = FRoot then continue;
      Ancestor := Element.Parent;
      while Assigned(Ancestor) and (Elements.IndexOf(Ancestor) < 0) do
        Ancestor := Ancestor.Parent;
      if Ancestor = nil then List.Add(Element);
    end;
end;

procedure TLfsUILayout.Delete(Elements: TList);
var
  Top: TList;
  i: Integer;
begin
  Top := TList.Create;
  try
    // A copy: Elements may be the selection, which shrinks
    TopLevel(Elements, Top);
    for i := 0 to Top.Count - 1 do
      begin
        Unselect(Top[i]);
        TLfsUIElement(Top[i]).Free;
      end;
  finally
    Top.Free;
  end;
end;

function TLfsUILayout.ElementAt(const P: TPoint): TLfsUIElement;

  function TopAt(Parent: TLfsUIElement): TLfsUIElement;
  var
    i: Integer;
  begin
    for i := Parent.ChildCount - 1 downto 0 do
      begin
        Result := TopAt(Parent.Children[i]);
        if Assigned(Result) then exit;
        Result := Parent.Children[i];
        if (Result.Kind <> ekGroup) and PtInRect(Result.BoundsRect, P) then exit;
      end;
    Result := nil;
  end;

begin
  Result := TopAt(FRoot);
end;

function TLfsUILayout.ContainerOf(const R: TRect; Moving: TList): TLfsUIElement;

  // The innermost panel in Parent (its groups looked into) that holds R; nil for none
  function TopPanel(Parent: TLfsUIElement): TLfsUIElement;
  var
    i: Integer;
    Child: TLfsUIElement;
  begin
    for i := Parent.ChildCount - 1 downto 0 do
      begin
        Child := Parent.Children[i];
        if Assigned(Moving) and (Moving.IndexOf(Child) >= 0) then continue;
        if Child.Kind = ekGroup then
          begin
            Result := TopPanel(Child);
            if Assigned(Result) then exit;
            continue;
          end;
        if (Child.Kind <> ekPanel) or not LfsUIContainsRect(Child.BoundsRect, R) then continue;
        Result := TopPanel(Child);
        if Result = nil then Result := Child;
        exit;
      end;
    Result := nil;
  end;

begin
  Result := TopPanel(FRoot);
  if Result = nil then Result := FRoot;
end;

// An element still in NewParent stays in its group; one put in another panel leaves it
procedure TLfsUILayout.Reparent(Element, NewParent: TLfsUIElement);
begin
  if (Element.Panel <> NewParent) and not Element.IsAncestorOf(NewParent) then
    NewParent.Insert(Element, -1);
end;

procedure TLfsUILayout.Adopt(Elements: TList);
var
  i: Integer;
  Element: TLfsUIElement;
begin
  for i := 0 to Elements.Count - 1 do
    begin
      Element := Elements[i];
      Reparent(Element, ContainerOf(Element.BoundsRect, Elements));
    end;
end;

procedure TLfsUILayout.MoveBy(Elements: TList; var DX, DY: Integer);
var
  i: Integer;
  R: TRect;
begin
  for i := 0 to Elements.Count - 1 do
    begin
      R := TLfsUIElement(Elements[i]).TreeRect;
      DX := EnsureRange(DX, -R.Left, LfsUIScreenUnits - R.Right);
      DY := EnsureRange(DY, -R.Top, LfsUIScreenUnits - R.Bottom);
    end;
  if (DX = 0) and (DY = 0) then exit;
  for i := 0 to Elements.Count - 1 do
    TLfsUIElement(Elements[i]).Offset(DX, DY);
end;

procedure TLfsUILayout.MoveElements(Elements: TList; DX, DY: Integer);
begin
  MoveBy(Elements, DX, DY);
  Adopt(Elements);
end;

procedure TLfsUILayout.BringToFront(Elements: TList);
var
  i: Integer;
  Element: TLfsUIElement;
begin
  for i := 0 to Elements.Count - 1 do
    begin
      Element := Elements[i];
      Element.Parent.Insert(Element, -1);
    end;
end;

procedure TLfsUILayout.SendToBack(Elements: TList);
var
  i: Integer;
  Element: TLfsUIElement;
begin
  for i := Elements.Count - 1 downto 0 do
    begin
      Element := Elements[i];
      Element.Parent.Insert(Element, 0);
    end;
end;

function TLfsUILayout.Group(Elements: TList): TLfsUIElement;
var
  Top, Members: TList;
  Parent: TLfsUIElement;
  i, First: Integer;
begin
  Result := nil;
  Top := TList.Create;
  Members := TList.Create;
  try
    TopLevel(Elements, Top);
    Parent := SharedParent(Top);
    if Parent = nil then
      raise ELfsUILayout.Create('The elements of a group are in one panel or group');
    // In their drawing order
    for i := 0 to Parent.ChildCount - 1 do
      if Top.IndexOf(Parent.Children[i]) >= 0 then Members.Add(Parent.Children[i]);
    First := TLfsUIElement(Members[0]).Index;
    Result := TLfsUIElement.Create(ekGroup);
    Parent.Insert(Result, First);
    for i := 0 to Members.Count - 1 do
      Result.Insert(Members[i], -1);
  finally
    Members.Free;
    Top.Free;
  end;
end;

// The parent all the elements share; nil for none (or no elements)
function TLfsUILayout.SharedParent(Elements: TList): TLfsUIElement;
var
  i: Integer;
begin
  Result := nil;
  if Elements.Count = 0 then exit;
  Result := TLfsUIElement(Elements[0]).Parent;
  for i := 1 to Elements.Count - 1 do
    if TLfsUIElement(Elements[i]).Parent <> Result then
      begin
        Result := nil;
        exit;
      end;
end;

// Takes a group away, its elements put in its place (added to Released when it is given)
procedure TLfsUILayout.Dissolve(Group: TLfsUIElement; Released: TList);
var
  Child: TLfsUIElement;
  Index: Integer;
begin
  Index := Group.Index;
  while Group.ChildCount > 0 do
    begin
      Child := Group.Children[0];
      Group.Parent.Insert(Child, Index);
      if Assigned(Released) then Released.Add(Child);
      Inc(Index);
    end;
  if Assigned(Released) then Released.Remove(Group);
  Unselect(Group);
  Group.Free;
end;

procedure TLfsUILayout.Ungroup(Elements, Released: TList);
var
  All: TList;
  i: Integer;
begin
  Released.Clear;
  All := TList.Create;
  try
    GetElements(All, true);
    for i := 0 to All.Count - 1 do
      if (TLfsUIElement(All[i]).Kind = ekGroup) and (Elements.IndexOf(All[i]) >= 0) then
        Dissolve(All[i], Released);
  finally
    All.Free;
  end;
end;

// Groups left without elements are taken away, the innermost first
procedure TLfsUILayout.PruneGroups;
var
  All: TList;
  i: Integer;
begin
  All := TList.Create;
  try
    GetElements(All, true);
    for i := All.Count - 1 downto 0 do
      if (TLfsUIElement(All[i]).Kind = ekGroup) and (TLfsUIElement(All[i]).ChildCount = 0) then
        Dissolve(All[i], nil);
  finally
    All.Free;
  end;
end;

{ Selection }

procedure TLfsUILayout.SelectionChanged;
begin
  FSelectionChanged := FUpdateCount > 0;
  if not FSelectionChanged then Notify(true);
end;

function TLfsUILayout.GetSelected(Index: Integer): TLfsUIElement;
begin
  Result := FSelection[Index];
end;

function TLfsUILayout.GetSelectedCount: Integer;
begin
  Result := FSelection.Count;
end;

procedure TLfsUILayout.Select(Element: TLfsUIElement; Extend: boolean = false);
begin
  if not Extend then FSelection.Clear;
  if Assigned(Element) and (Element <> FRoot) and (FSelection.IndexOf(Element) < 0) then
    FSelection.Add(Element);
  SelectionChanged;
end;

procedure TLfsUILayout.SelectList(List: TList);
var
  i: Integer;
begin
  FSelection.Clear;
  for i := 0 to List.Count - 1 do
    if (List[i] <> FRoot) and (FSelection.IndexOf(List[i]) < 0) then
      FSelection.Add(List[i]);
  SelectionChanged;
end;

procedure TLfsUILayout.Toggle(Element: TLfsUIElement);
begin
  if FSelection.Remove(Element) < 0 then FSelection.Add(Element);
  SelectionChanged;
end;

procedure TLfsUILayout.SelectAll;
begin
  GetElements(FSelection, true);
  SelectionChanged;
end;

procedure TLfsUILayout.ClearSelection;
begin
  if FSelection.Count = 0 then exit;
  FSelection.Clear;
  SelectionChanged;
end;

// Takes the element and its descendants out of the selection
procedure TLfsUILayout.Unselect(Element: TLfsUIElement);
var
  i, Before: Integer;
begin
  Before := FSelection.Count;
  for i := FSelection.Count - 1 downto 0 do
    if (FSelection[i] = Element) or Element.IsAncestorOf(FSelection[i]) then
      FSelection.Delete(i);
  if FSelection.Count <> Before then SelectionChanged;
end;

function TLfsUILayout.IsSelected(Element: TLfsUIElement): boolean;
begin
  Result := FSelection.IndexOf(Element) >= 0;
end;

procedure TLfsUILayout.GetTopSelection(List: TList);
begin
  TopLevel(FSelection, List);
end;

procedure TLfsUILayout.GetSelectedMembers(List: TList);

  procedure AddMember(Element: TLfsUIElement);
  var
    i: Integer;
  begin
    if Element.Kind = ekGroup then
      for i := 0 to Element.ChildCount - 1 do
        AddMember(Element.Children[i])
    else if List.IndexOf(Element) < 0 then
      List.Add(Element);
  end;

var
  i: Integer;
begin
  List.Clear;
  for i := 0 to FSelection.Count - 1 do
    AddMember(FSelection[i]);
end;

function TLfsUILayout.Selectable(Element: TLfsUIElement): TLfsUIElement;

  // A group with a selected element in it is open
  function Open(Group: TLfsUIElement): boolean;
  var
    i: Integer;
  begin
    Result := true;
    for i := 0 to FSelection.Count - 1 do
      if Group.IsAncestorOf(FSelection[i]) then exit;
    Result := false;
  end;

begin
  Result := Element;
  while Assigned(Result) and Assigned(Result.Parent) and (Result.Parent.Kind = ekGroup) and
    not Open(Result.Parent) do
    Result := Result.Parent;
end;

function TLfsUILayout.SelectionSummary: string;
var
  Element: TLfsUIElement;
  R: TRect;
begin
  case SelectedCount of
    0: Result := Format('%d elements', [Count]);
    1:
      begin
        Element := Selected[0];
        R := Element.BoundsRect;
        if Element.Kind = ekGroup then
          Result := Format('group of %d', [Element.ChildCount])
        else
          Result := Format('%s %d', [LfsUIElementKindNames[Element.Kind], Element.ClickID]);
        Result := Format('%s: %d, %d  %d x %d', [Result, R.Left, R.Top, R.Right - R.Left, R.Bottom - R.Top]);
      end;
  else
    Result := Format('%d selected', [SelectedCount]);
  end;
end;

const
  DeleteCommand = 0;
  FrontCommand = 1;
  BackCommand = 2;
  GroupCommand = 3;

procedure TLfsUILayout.ChangeTopSelection(Command: Integer);
var
  Elements: TList;
begin
  Elements := TList.Create;
  BeginUpdate;
  try
    GetTopSelection(Elements);
    case Command of
      DeleteCommand: Delete(Elements);
      FrontCommand: BringToFront(Elements);
      BackCommand: SendToBack(Elements);
      GroupCommand: Select(Group(Elements));
    end;
  finally
    EndUpdate;
    Elements.Free;
  end;
end;

procedure TLfsUILayout.DeleteSelection;
begin
  ChangeTopSelection(DeleteCommand);
end;

procedure TLfsUILayout.BringSelectionToFront;
begin
  ChangeTopSelection(FrontCommand);
end;

procedure TLfsUILayout.SendSelectionToBack;
begin
  ChangeTopSelection(BackCommand);
end;

procedure TLfsUILayout.GroupSelection;
begin
  ChangeTopSelection(GroupCommand);
end;

procedure TLfsUILayout.UngroupSelection;
var
  Elements, Released: TList;
  i: Integer;
begin
  Elements := TList.Create;
  Released := TList.Create;
  BeginUpdate;
  try
    // A copy: ungrouping takes the groups out of the selection
    Elements.Assign(FSelection);
    Ungroup(Elements, Released);
    for i := 0 to FSelection.Count - 1 do
      if Released.IndexOf(FSelection[i]) < 0 then Released.Add(FSelection[i]);
    SelectList(Released);
  finally
    EndUpdate;
    Released.Free;
    Elements.Free;
  end;
end;

function TLfsUILayout.CanGroup: boolean;
var
  Top: TList;
begin
  Top := TList.Create;
  try
    GetTopSelection(Top);
    Result := (Top.Count >= 2) and Assigned(SharedParent(Top));
  finally
    Top.Free;
  end;
end;

function TLfsUILayout.HasSelected(Kind: TLfsUIElementKind): boolean;
var
  i: Integer;
begin
  Result := true;
  for i := 0 to FSelection.Count - 1 do
    if TLfsUIElement(FSelection[i]).Kind = Kind then exit;
  Result := false;
end;

type
  TIntegers = array of Integer;

// New starts of the elements along one axis: Starts and Sizes of the elements, AreaStart and
// AreaSize of their parent
procedure Arrange(Alignment: TLfsUIAlignment; var Starts: TIntegers; const Sizes: TIntegers;
  AreaStart, AreaSize: Integer);
var
  i, j, n, First, Last, Total, Gap, Position, Swap: Integer;
  Order: TIntegers;
begin
  n := Length(Starts);
  First := MaxInt;
  Last := -MaxInt;
  Total := 0;
  for i := 0 to n - 1 do
    begin
      First := Min(First, Starts[i]);
      Last := Max(Last, Starts[i] + Sizes[i]);
      Inc(Total, Sizes[i]);
    end;
  case Alignment of
    laStart:
      for i := 0 to n - 1 do
        Starts[i] := First;
    laCenter:
      for i := 0 to n - 1 do
        Starts[i] := First + (Last - First - Sizes[i]) div 2;
    laEnd:
      for i := 0 to n - 1 do
        Starts[i] := Last - Sizes[i];
    laCenterInParent:
      for i := 0 to n - 1 do
        Inc(Starts[i], AreaStart + (AreaSize - (Last - First)) div 2 - First);
    laSpaceEvenly:
      begin
        // In the order they are in, equal gaps across the parent
        SetLength(Order, n);
        for i := 0 to n - 1 do
          Order[i] := i;
        for i := 1 to n - 1 do
          for j := i downto 1 do
            if Starts[Order[j]] < Starts[Order[j - 1]] then
              begin
                Swap := Order[j];
                Order[j] := Order[j - 1];
                Order[j - 1] := Swap;
              end;
        Gap := (AreaSize - Total) div (n + 1);
        Position := AreaStart + Gap;
        for i := 0 to n - 1 do
          begin
            Starts[Order[i]] := Position;
            Inc(Position, Sizes[Order[i]] + Gap);
          end;
      end;
  end;
end;

procedure TLfsUILayout.AlignSelection(Horizontal, Vertical: TLfsUIAlignment);
var
  Elements, One: TList;
  Lefts, Tops, Widths, Heights: TIntegers;
  Area, R: TRect;
  i: Integer;
  Element: TLfsUIElement;
begin
  Elements := TList.Create;
  One := TList.Create;
  try
    GetTopSelection(Elements);
    if Elements.Count = 0 then exit;
    SetLength(Lefts, Elements.Count);
    SetLength(Tops, Elements.Count);
    SetLength(Widths, Elements.Count);
    SetLength(Heights, Elements.Count);
    for i := 0 to Elements.Count - 1 do
      begin
        R := TLfsUIElement(Elements[i]).BoundsRect;
        Lefts[i] := R.Left;
        Tops[i] := R.Top;
        Widths[i] := R.Right - R.Left;
        Heights[i] := R.Bottom - R.Top;
      end;
    Area := TLfsUIElement(Elements[0]).Panel.BoundsRect;
    Arrange(Horizontal, Lefts, Widths, Area.Left, Area.Right - Area.Left);
    Arrange(Vertical, Tops, Heights, Area.Top, Area.Bottom - Area.Top);
    BeginUpdate;
    try
      for i := 0 to Elements.Count - 1 do
        begin
          Element := Elements[i];
          R := Element.BoundsRect;
          One.Clear;
          One.Add(Element);
          MoveElements(One, Lefts[i] - R.Left, Tops[i] - R.Top);
        end;
    finally
      EndUpdate;
    end;
  finally
    One.Free;
    Elements.Free;
  end;
end;

{ Layouts }


procedure TLfsUILayout.WriteElement(Node: IXMLNode; Element: TLfsUIElement);
var
  i: Integer;
begin
  if Element.Kind = ekGroup then
    Node := Node.AddChild(GroupTag)
  else
    begin
      Node := Node.AddChild(ElementTag);
      Node.Attributes['type'] := LfsUIElementKindNames[Element.Kind];
      Element.WriteXML(Node);
      if Element.Anchors <> LfsUIDefaultAnchors then
        Node.Attributes[AnchorsAttribute] := AnchorsText(Element.Anchors);
      if Element.OnClickName <> '' then Node.Attributes[LfsUIOnClickAttr] := Element.OnClickName;
      if Element.OnTypeName <> '' then Node.Attributes[LfsUIOnTypeAttr] := Element.OnTypeName;
    end;
  for i := 0 to Element.ChildCount - 1 do
    WriteElement(Node, Element.Children[i]);
end;

function TLfsUILayout.ToXML(Elements: TList = nil): string;
var
  Doc: IXMLDocument;
begin
  Doc := LfsNewXMLDocument;
  Doc.Active := true;
  WriteElements(Doc.Node, Elements);
  Result := Doc.XML.Text;
end;

// A <ui> node under Parent with Elements (nil: every element)
procedure TLfsUILayout.WriteElements(Parent: IXMLNode; Elements: TList);
var
  Node: IXMLNode;
  i: Integer;
begin
  Node := Parent.AddChild(LayoutTag);
  if Elements = nil then
    for i := 0 to FRoot.ChildCount - 1 do
      WriteElement(Node, FRoot.Children[i])
  else
    for i := 0 to Elements.Count - 1 do
      WriteElement(Node, Elements[i]);
end;

procedure TLfsUILayout.WriteXML(Parent: IXMLNode);
begin
  WriteElements(Parent, nil);
end;

procedure TLfsUILayout.ReadXML(Parent: IXMLNode);
var
  Node: IXMLNode;
begin
  Node := Parent.ChildNodes.FindNode(LayoutTag);
  if Assigned(Node) then Restore(Node.XML, [], true) else Restore('<' + LayoutTag + '/>', [], true);
end;

procedure TLfsUILayout.MarkSaved;
begin
  FSaved := FXml;
end;

// The elements of the layout, added to Parent; the list holds the top level ones. An element
// whose ClickID is taken or out of range gets a free one.
// AvoidReserved: elements pasted take free IDs for the reserved ones too (a layout read keeps them)
function TLfsUILayout.ReadElements(Doc: IXMLDocument; Parent: TLfsUIElement; AvoidReserved: boolean = false): TList;

  procedure ReadChildren(Node: IXMLNode; Parent: TLfsUIElement; TopLevel: TList);
  var
    i: Integer;
    Child: IXMLNode;
    Element: TLfsUIElement;
    ID: Integer;
  begin
    for i := 0 to Node.ChildNodes.Count - 1 do
      begin
        Child := Node.ChildNodes[i];
        if (Child.NodeName <> GroupTag) and (Child.NodeName <> ElementTag) then continue;
        if Child.NodeName = GroupTag then
          Element := TLfsUIElement.Create(ekGroup)
        else
          begin
            Element := TLfsUIElement.Create(KindOf(LfsAttr(Child, 'type')));
            Element.ReadXML(Child, []);
            Element.OnClickName := LfsAttr(Child, LfsUIOnClickAttr);
            Element.OnTypeName := LfsAttr(Child, LfsUIOnTypeAttr);
            if Child.HasAttribute(AnchorsAttribute) then
              Element.Anchors := AnchorsOf(LfsAttr(Child, AnchorsAttribute));
            Element.BoundsRect := Element.BoundsRect;
            // Not in the tree yet: Find and FreeID see the others only
            ID := Element.ClickID;
            if (ID > CLICKID_MAX) or Assigned(Find(ID)) or AvoidReserved and (ID in FReserved) then
              try
                ID := NeedID;
              except
                Element.Free;
                raise;
              end;
            Element.ClickID := ID;
          end;
        Parent.Insert(Element, -1);
        if Assigned(TopLevel) then TopLevel.Add(Element);
        ReadChildren(Child, Element, nil);
      end;
  end;

begin
  Result := TList.Create;
  try
    if Assigned(Doc.DocumentElement) then
      ReadChildren(Doc.DocumentElement, Parent, Result);
  except
    Result.Free;
    raise;
  end;
end;

// Replaces the elements with those of the layout, selecting those of SelectedKeys
// (SelectionKey). Reset: a layout loaded afresh, without history and not modified.
procedure TLfsUILayout.Restore(const Xml: string; const SelectedKeys: array of Integer;
  Reset: boolean);
var
  Doc: IXMLDocument;
  i: Integer;
  Element: TLfsUIElement;
begin
  FSelection.Clear;
  while FRoot.ChildCount > 0 do
    FRoot.Children[FRoot.ChildCount - 1].Free;
  Doc := LfsNewXMLDocument;
  Doc.XML.Text := Xml;
  Doc.Active := true;
  ReadElements(Doc, FRoot).Free;
  for i := 0 to High(SelectedKeys) do
    begin
      Element := KeyElement(SelectedKeys[i]);
      if Assigned(Element) then FSelection.Add(Element);
    end;
  FXml := ToXML;
  if Reset then
    begin
      FUndo.Clear;
      FRedo.Clear;
      FSaved := FXml;
    end;
  Notify(false);
  SelectionChanged;
end;

procedure TLfsUILayout.Assign(Source: TPersistent);
begin
  if Source is TLfsUILayout then
    Restore(TLfsUILayout(Source).FXml, [], true)
  else
    inherited;
end;

procedure TLfsUILayout.LoadFromFile(const FileName: string);
var
  Doc: IXMLDocument;
begin
  // The file's own encoding is read by the parser
  Doc := LfsNewXMLDocument;
  Doc.LoadFromFile(FileName);
  Restore(Doc.XML.Text, [], true);
end;

procedure TLfsUILayout.SaveToFile(const FileName: string);
var
  Doc: IXMLDocument;
begin
  Doc := LfsNewXMLDocument;
  Doc.XML.Text := FXml;
  Doc.Active := true;
  LfsSaveXMLDocument(Doc, FileName);
  FSaved := FXml;
end;

function TLfsUILayout.Paste(const Xml: string): boolean;
var
  Doc: IXMLDocument;
  Pasted, Existing: TList;
  i, j, DX, DY, Tries: Integer;
  Overlaps: boolean;
begin
  Result := false;
  Doc := LfsNewXMLDocument;
  try
    Doc.XML.Text := Xml;
    Doc.Active := true;
  except
    // Not a layout
    exit;
  end;
  if (Doc.DocumentElement = nil) or (Doc.DocumentElement.NodeName <> LayoutTag) then exit;
  Existing := TList.Create;
  BeginUpdate;
  try
    GetElements(Existing);
    Pasted := ReadElements(Doc, FRoot, true);
    try
      Result := Pasted.Count > 0;
      // Copies pasted where they were are moved aside, as far as the screen allows
      for Tries := 1 to 20 do
        begin
          Overlaps := false;
          for i := 0 to Pasted.Count - 1 do
            for j := 0 to Existing.Count - 1 do
              if EqualRect(TLfsUIElement(Pasted[i]).BoundsRect, TLfsUIElement(Existing[j]).BoundsRect) then
                Overlaps := true;
          if not Overlaps then break;
          DX := PasteOffset;
          DY := PasteOffset;
          MoveBy(Pasted, DX, DY);
          if (DX = 0) and (DY = 0) then break;
        end;
      Adopt(Pasted);
      SelectList(Pasted);
    finally
      Pasted.Free;
    end;
  finally
    Existing.Free;
    EndUpdate;
  end;
end;

{ History }

function TLfsUILayout.GetModified: boolean;
begin
  Result := FXml <> FSaved;
end;

function TLfsUILayout.CanUndo: boolean;
begin
  Result := FUndo.Count > 0;
end;

function TLfsUILayout.CanRedo: boolean;
begin
  Result := FRedo.Count > 0;
end;

// An element kept across a Restore: the ClickID of its first button, and how many levels up
// from it the element is (a group has no ClickID of its own); -1 for none
function TLfsUILayout.SelectionKey(Element: TLfsUIElement): Integer;
var
  Button: TLfsUIElement;
  Levels: Integer;
begin
  Button := Element;
  Levels := 0;
  while Assigned(Button) and (Button.Kind = ekGroup) do
    begin
      if Button.ChildCount = 0 then Button := nil else Button := Button.Children[0];
      Inc(Levels);
    end;
  if Button = nil then Result := -1 else Result := Button.ClickID + Levels * (CLICKID_MAX + 1);
end;

// Up through groups only: a group gone leaves the element (or inner group) selected
function TLfsUILayout.KeyElement(Key: Integer): TLfsUIElement;
var
  i: Integer;
begin
  Result := nil;
  if Key < 0 then exit;
  Result := Find(Key mod (CLICKID_MAX + 1));
  for i := 1 to Key div (CLICKID_MAX + 1) do
    if Assigned(Result) and (Result.Parent.Kind = ekGroup) then Result := Result.Parent;
end;

// Goes back to the last layout of Back, keeping the current one in Forward; the elements
// selected stay selected
procedure TLfsUILayout.Step(Back, Forward: TStringList);
var
  Xml: string;
  i: Integer;
  Keys: array of Integer;
begin
  if Back.Count = 0 then exit;
  Xml := Back[Back.Count - 1];
  Back.Delete(Back.Count - 1);
  Forward.Add(FXml);
  SetLength(Keys, FSelection.Count);
  for i := 0 to FSelection.Count - 1 do
    Keys[i] := SelectionKey(Selected[i]);
  Restore(Xml, Keys, false);
end;

procedure TLfsUILayout.Undo;
begin
  Step(FUndo, FRedo);
end;

procedure TLfsUILayout.Redo;
begin
  Step(FRedo, FUndo);
end;

{ Clipboard }

var
  CF_LFSUI: Word; // the layout's clipboard format: a layout as text

procedure TLfsUILayout.CopyToClipboard;
var
  Elements: TList;
  Xml: string;
  Data: THandle;
begin
  Elements := TList.Create;
  try
    GetTopSelection(Elements);
    if Elements.Count = 0 then exit;
    Xml := ToXML(Elements);
  finally
    Elements.Free;
  end;
  Data := GlobalAlloc(GMEM_MOVEABLE, (Length(Xml) + 1) * SizeOf(Char));
  Move(PChar(Xml)^, GlobalLock(Data)^, (Length(Xml) + 1) * SizeOf(Char));
  GlobalUnlock(Data);
  Clipboard.Open;
  try
    Clipboard.AsText := Xml;
    // The clipboard owns the memory from here
    Clipboard.SetAsHandle(CF_LFSUI, Data);
  finally
    Clipboard.Close;
  end;
end;

procedure TLfsUILayout.CutToClipboard;
begin
  CopyToClipboard;
  DeleteSelection;
end;

function TLfsUILayout.CanPaste: boolean;
begin
  Result := Clipboard.HasFormat(CF_LFSUI) or Clipboard.HasFormat(CF_TEXT);
end;

function TLfsUILayout.PasteFromClipboard: boolean;
var
  Data: THandle;
  Xml: string;
begin
  if Clipboard.HasFormat(CF_LFSUI) then
    begin
      Clipboard.Open;
      try
        Data := Clipboard.GetAsHandle(CF_LFSUI);
        Xml := PChar(GlobalLock(Data));
        GlobalUnlock(Data);
      finally
        Clipboard.Close;
      end;
    end
  else
    Xml := Clipboard.AsText;
  Result := Paste(Xml);
end;

{ TLfsUILinkTarget }

function ClientsOf(Server: TComponent): TList;
begin
  Result := TLfsUILinkTarget(Server).FClients;
end;

constructor TLfsUILinkTarget.Create(AOwner: TComponent);
begin
  inherited;
  FClients := TList.Create;
end;

destructor TLfsUILinkTarget.Destroy;
begin
  FreeAndNil(FClients);
  inherited;
end;

class procedure TLfsUILinkTarget.Link(Client: TComponent; var Target; Value: TLfsUILinkTarget);
begin
  LfsRelink(Client, TComponent(Target), Value, ClientsOf);
end;

procedure TLfsUILinkTarget.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and Assigned(FClients) then FClients.Remove(AComponent);
end;

{ TLfsUILayoutLink }

destructor TLfsUILayoutLink.Destroy;
begin
  FOnChange := nil;
  FOnSelectionChange := nil;
  SetLayout(nil);
  inherited;
end;

procedure TLfsUILayoutLink.SetLayout(const Value: TLfsUILayout);
begin
  if Value = FLayout then exit;
  TLfsUILinkTarget.Link(Self, FLayout, Value);
  Changed(false);
end;

procedure TLfsUILayoutLink.SetSource(const Value: TLfsUILayoutSource);
begin
  if Value = FSource then exit;
  TLfsUILinkTarget.Link(Self, FSource, Value);
  if Assigned(FSource) then SetLayout(FSource.Layout) else SetLayout(nil);
end;

// The layout or the source is going
procedure TLfsUILayoutLink.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  if AComponent = FSource then
    begin
      FSource := nil;
      SetLayout(nil);
    end;
  if AComponent = FLayout then
    begin
      FLayout := nil;
      Changed(false);
    end;
end;

// Not while the view is going
procedure TLfsUILayoutLink.Changed(Selection: boolean);
var
  Event: TNotifyEvent;
begin
  if Assigned(Owner) and (csDestroying in Owner.ComponentState) then exit;
  if Selection then Event := FOnSelectionChange else Event := FOnChange;
  if Assigned(Event) then Event(Self);
end;

{ TLfsUILayoutSource }

procedure TLfsUILayoutSource.SetReadOnly(const Value: boolean);
begin
  if Value = FReadOnly then exit;
  FReadOnly := Value;
  if Assigned(Layout) then Layout.Redraw;
end;

procedure TLfsUILayoutSource.LayoutChanged;
var
  i: Integer;
begin
  if (FClients = nil) or (csDestroying in ComponentState) then exit;
  for i := FClients.Count - 1 downto 0 do
    if TObject(FClients[i]) is TLfsUILayoutLink then
      TLfsUILayoutLink(FClients[i]).SetLayout(Layout);
end;

{ TLfsUILayoutControl }

constructor TLfsUILayoutControl.Create(AOwner: TComponent);
begin
  inherited;
  FBorderStyle := bsSingle;
  FLayoutLink := TLfsUILayoutLink.Create(Self);
  FLayoutLink.OnChange := LinkChange;
  FLayoutLink.OnSelectionChange := LinkSelectionChange;
end;

function TLfsUILayoutControl.GetLayout: TLfsUILayout;
begin
  Result := FLayoutLink.Layout;
end;

function TLfsUILayoutControl.GetProject: TLfsUILayoutSource;
begin
  Result := FLayoutLink.Source;
end;

procedure TLfsUILayoutControl.SetProject(const Value: TLfsUILayoutSource);
begin
  FLayoutLink.Source := Value;
end;

procedure TLfsUILayoutControl.LinkChange(Sender: TObject);
begin
  LayoutChanged;
end;

procedure TLfsUILayoutControl.LinkSelectionChange(Sender: TObject);
begin
  SelectionChanged;
end;

procedure TLfsUILayoutControl.LayoutChanged;
begin
  Invalidate;
end;

procedure TLfsUILayoutControl.SelectionChanged;
begin
  LayoutChanged;
end;

// The frame of a tree view: one pixel in the theme's colour (WMNCPaint paints it on WS_BORDER)
function TLfsUILayoutControl.ThemedFrame: boolean;
begin
  Result := (FBorderStyle = bsSingle) and Ctl3D and ThemeServices.ThemesEnabled;
end;

// The window styles of the frame: a line (WS_BORDER) or the sunken edge (WS_EX_CLIENTEDGE)
procedure TLfsUILayoutControl.FrameStyles(out Style, ExStyle: DWORD);
begin
  Style := 0;
  ExStyle := 0;
  if FBorderStyle <> bsSingle then exit;
  if NewStyleControls and Ctl3D and not ThemedFrame then
    ExStyle := WS_EX_CLIENTEDGE
  else
    Style := WS_BORDER;
end;

procedure TLfsUILayoutControl.CreateParams(var Params: TCreateParams);
var
  Style, ExStyle: DWORD;
begin
  inherited;
  FrameStyles(Style, ExStyle);
  Params.Style := Params.Style or Style;
  Params.ExStyle := Params.ExStyle or ExStyle;
end;

// The frame's styles set on the window, which keeps its state (the scroll bars, the editor)
procedure TLfsUILayoutControl.UpdateFrame;
var
  Style, ExStyle: DWORD;
begin
  if not HandleAllocated then exit;
  FrameStyles(Style, ExStyle);
  SetWindowLong(Handle, GWL_STYLE, Longint(DWORD(GetWindowLong(Handle, GWL_STYLE)) and not WS_BORDER or Style));
  SetWindowLong(Handle, GWL_EXSTYLE, Longint(DWORD(GetWindowLong(Handle, GWL_EXSTYLE)) and not WS_EX_CLIENTEDGE or ExStyle));
  SetWindowPos(Handle, 0, 0, 0, 0, 0, SWP_FRAMECHANGED or SWP_NOMOVE or SWP_NOSIZE or
    SWP_NOZORDER or SWP_NOACTIVATE);
end;

procedure TLfsUILayoutControl.SetBorderStyle(const Value: TBorderStyle);
begin
  if Value = FBorderStyle then exit;
  FBorderStyle := Value;
  UpdateFrame;
end;

procedure TLfsUILayoutControl.WMNCPaint(var Message: TMessage);
begin
  inherited;
  if ThemedFrame then LfsPaintFrame(Self);
end;

procedure LfsPaintFrame(Control: TWinControl);
var
  Theme: HTHEME;
  Color: COLORREF;
  DC: HDC;
  R: TRect;
  Brush: HBRUSH;
begin
  if ThemeServices.ThemesEnabled then Theme := OpenThemeData(Control.Handle, 'TreeView') else Theme := 0;
  if (Theme = 0) or (GetThemeColor(Theme, 0, 0, TMT_BORDERCOLOR, Color) <> S_OK) then
    Color := ColorToRGB(clBtnShadow);
  if Theme <> 0 then CloseThemeData(Theme);
  DC := GetWindowDC(Control.Handle);
  Brush := CreateSolidBrush(Color);
  try
    GetWindowRect(Control.Handle, R);
    OffsetRect(R, -R.Left, -R.Top);
    FrameRect(DC, R, Brush);
  finally
    DeleteObject(Brush);
    ReleaseDC(Control.Handle, DC);
  end;
end;

// Themes turned on or off (as by high contrast): the line or the sunken edge
procedure TLfsUILayoutControl.WMThemeChanged(var Message: TMessage);
begin
  inherited;
  UpdateFrame;
end;

// The wheel over the control is its own (the form gives it to the focused control otherwise)
procedure TLfsUILayoutControl.MouseWheelHandler(var Message: TMessage);
begin
  Message.Result := Perform(CM_MOUSEWHEEL, Message.WParam, Message.LParam);
end;

procedure LfsSetScrollBar(Control: TWinControl; Bar, Max, Page, Pos: Integer);
var
  Info: TScrollInfo;
begin
  if not Control.HandleAllocated then exit;
  FillChar(Info, SizeOf(Info), 0);
  Info.cbSize := SizeOf(Info);
  Info.fMask := SIF_RANGE or SIF_PAGE or SIF_POS;
  Info.nMax := Max;
  Info.nPage := Page;
  Info.nPos := Pos;
  SetScrollInfo(Control.Handle, Bar, Info, true);
end;

function LfsScrollPosition(Control: TWinControl; Bar, Code, Pos, Line, Page: Integer): Integer;
var
  Info: TScrollInfo;
begin
  case Code of
    SB_LINEUP: Result := Pos - Line;
    SB_LINEDOWN: Result := Pos + Line;
    SB_PAGEUP: Result := Pos - Page;
    SB_PAGEDOWN: Result := Pos + Page;
    SB_TOP: Result := -MaxInt div 2;
    SB_BOTTOM: Result := MaxInt div 2;
    SB_THUMBTRACK, SB_THUMBPOSITION:
      begin
        FillChar(Info, SizeOf(Info), 0);
        Info.cbSize := SizeOf(Info);
        Info.fMask := SIF_TRACKPOS;
        GetScrollInfo(Control.Handle, Bar, Info);
        Result := Info.nTrackPos;
      end;
  else
    Result := Pos;
  end;
end;

// The frame follows Ctl3D
procedure TLfsUILayoutControl.CMCtl3DChanged(var Message: TMessage);
begin
  inherited;
  UpdateFrame;
end;

initialization
  CF_LFSUI := RegisterClipboardFormat('LfsUILayout.Layout');

end.
