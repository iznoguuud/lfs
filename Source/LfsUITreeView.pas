{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUITreeView;

{$INCLUDE .\LfsDefines.inc}

// The screens of a TLfsUIProject (Project) as a tree: the top nodes are its screens
// (OnScreenText gives their texts), each with every element of its layout under its panel or
// group, in drawing order. The tree's layout (Layout) is that of the screen edited (Edited), its
// selection the tree's, which every view of it shows (Ctrl+click and Shift+click select several).
// With nothing selected the screen edited's node is. A node of another screen selected makes that
// screen the edited one, then raises OnScreenSelect, and the element selected becomes the new
// layout's selection. Screens' nodes open and close by their buttons, a double click and the keyboard,
// never when a screen becomes the edited one.
// No horizontal scrolling: a node's text that is wider than the tree ends with '...', fitted again when the tree's
// width changes or a node opens; the mouse over it shows the whole text in a tip.
// A right click selects the node under the mouse as a click does (a node already selected keeps the selection), at
// once, then shows the menu of its kind: ScreenPopupMenu on a screen's node and off the nodes, ElementPopupMenu on an
// element's (PopupMenu when that one is not set). The menu key shows the menu of the selected node.

interface

uses
  Windows, Messages, Classes, Controls, ComCtrls, Menus, LfsTypes, LfsUILayout, LfsUIProject;

const
  // Posted to the tree: OnScreenSelect after the selection's notification
  CM_LFSUISCREENSELECT = WM_USER + 1;

type
  TLfsUIScreenSelectEvent = procedure(Sender: TObject; Screen: TLfsUIScreen) of object;
  TLfsUIScreenTextEvent = procedure(Sender: TObject; Screen: TLfsUIScreen; var Text: string) of object;

  TLfsUITreeView = class(TCustomTreeView)
  private
    FLink: TLfsUILayoutLink;
    FProject: TLfsUIProject;
    FOnScreenSelect: TLfsUIScreenSelectEvent;
    FOnScreenText: TLfsUIScreenTextEvent;
    FPendingScreen: TLfsUIScreen; // a node of it selected: OnScreenSelect when the message comes
    FPendingElement: TLfsUIElement;
    FShownLayout: TLfsUILayout; // the Layout the nodes were last shown for (compared only)
    FSyncing: boolean; // the selection is being set from the document
    FImages: array[0..4] of Integer; // indexes in Images: screen, panel, button, text, group
    FScreenPopupMenu: TPopupMenu;
    FElementPopupMenu: TPopupMenu;
    FFreeClick: boolean; // a right click off the nodes is being handled
    procedure SetScreenPopupMenu(const Value: TPopupMenu);
    procedure SetElementPopupMenu(const Value: TPopupMenu);
    procedure SelectNode(Node: TTreeNode);
    function PendScreen(Node: TTreeNode): boolean;
    function GetImage(Index: Integer): Integer;
    procedure SetImage(Index: Integer; Value: Integer);
    function GetLayout: TLfsUILayout;
    procedure DocumentChange(Sender: TObject);
    procedure DocumentSelectionChange(Sender: TObject);
    procedure SetProject(const Value: TLfsUIProject);
    procedure UpdateNode(Node: TTreeNode);
    function FitText(Node: TTreeNode; const Text: string): string;
    function NodeText(Node: TTreeNode): string;
    procedure CNNotify(var Message: TWMNotify); message CN_NOTIFY;
    procedure GetNodeData(Datas, Parents: TList);
    function ScreenNode(Screen: TLfsUIScreen): TTreeNode;
    function CurrentScreen: TLfsUIScreen;
    procedure UpdateTexts;
    procedure SyncSelection;
    procedure CMScreenSelect(var Message: TMessage); message CM_LFSUISCREENSELECT;
  protected
    procedure Change(Node: TTreeNode); override;
    procedure DoContextPopup(MousePos: TPoint; var Handled: Boolean); override;
    function GetPopupMenu: TPopupMenu; override;
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure Resize; override;
    procedure Expand(Node: TTreeNode); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
  public
    constructor Create(AOwner: TComponent); override;
    // Shows the layout again: the nodes when the elements moved, else only their texts
    procedure UpdateItems;
    // The layout shown: that of the screen edited of Project
    property Layout: TLfsUILayout read GetLayout;
  published
    // The screens shown as the top nodes, and the source of Layout (the screen edited)
    property Project: TLfsUIProject read FProject write SetProject;

    // Images of the nodes in Images, -1 for none
    property ScreenImageIndex: Integer index 0 read GetImage write SetImage default -1;
    property PanelImageIndex: Integer index 1 read GetImage write SetImage default -1;
    property ButtonImageIndex: Integer index 2 read GetImage write SetImage default -1;
    property TextImageIndex: Integer index 3 read GetImage write SetImage default -1;
    property GroupImageIndex: Integer index 4 read GetImage write SetImage default -1;
    property Align;
    property Anchors;
    property BorderStyle;
    property Color;
    property Constraints;
    property Enabled;
    property Font;
    property HideSelection default false;
    property Images;
    property Indent;
    property ParentColor default false;
    property ParentFont;
    property ParentShowHint;
    property PopupMenu;
    // The menus of a right click on a screen's node and on an element's
    property ScreenPopupMenu: TPopupMenu read FScreenPopupMenu write SetScreenPopupMenu;
    property ElementPopupMenu: TPopupMenu read FElementPopupMenu write SetElementPopupMenu;
    property RightClickSelect;
    property ShowButtons;
    property ShowHint;
    property ShowLines;
    property ShowRoot;
    property TabOrder;
    property TabStop default true;
    property Visible;
    property OnClick;
    property OnDblClick;
    property OnEnter;
    property OnExit;
    property OnKeyDown;
    property OnMouseDown;
    // A node of another screen than Layout's selected
    property OnScreenSelect: TLfsUIScreenSelectEvent read FOnScreenSelect write FOnScreenSelect;
    // The text of a screen's node (its name to begin with)
    property OnScreenText: TLfsUIScreenTextEvent read FOnScreenText write FOnScreenText;
  end;

implementation

uses
  SysUtils, CommCtrl;

{ TLfsUITreeView }

constructor TLfsUITreeView.Create(AOwner: TComponent);
var
  i: Integer;
begin
  inherited;
  ReadOnly := true;
  HideSelection := false;
  MultiSelect := true;
  MultiSelectStyle := [msControlSelect, msShiftSelect];
  for i := Low(FImages) to High(FImages) do
    FImages[i] := -1;
  FLink := TLfsUILayoutLink.Create(Self);
  FLink.OnChange := DocumentChange;
  FLink.OnSelectionChange := DocumentSelectionChange;
end;

function TLfsUITreeView.GetImage(Index: Integer): Integer;
begin
  Result := FImages[Index];
end;

procedure TLfsUITreeView.SetImage(Index: Integer; Value: Integer);
begin
  FImages[Index] := Value;
  if HandleAllocated then UpdateTexts;
end;

function TLfsUITreeView.GetLayout: TLfsUILayout;
begin
  Result := FLink.Layout;
end;

// Also the source of the tree's layout: the screen edited
procedure TLfsUITreeView.SetProject(const Value: TLfsUIProject);
begin
  if Value = FProject then exit;
  LfsRelink(Self, TComponent(FProject), Value);
  FLink.Source := Value;
  if HandleAllocated then UpdateItems;
end;

procedure TLfsUITreeView.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if Operation <> opRemove then exit;
  if AComponent = FScreenPopupMenu then FScreenPopupMenu := nil;
  if AComponent = FElementPopupMenu then FElementPopupMenu := nil;
  if AComponent = FProject then
    begin
      FProject := nil;
      if HandleAllocated and not (csDestroying in ComponentState) then UpdateItems;
    end;
end;

procedure TLfsUITreeView.SetScreenPopupMenu(const Value: TPopupMenu);
begin
  LfsRelink(Self, TComponent(FScreenPopupMenu), Value);
end;

procedure TLfsUITreeView.SetElementPopupMenu(const Value: TPopupMenu);
begin
  LfsRelink(Self, TComponent(FElementPopupMenu), Value);
end;

// The node right clicked made the selection now, as a click makes it, so that its menu works on it: another screen's
// node makes that screen the edited one (OnScreenSelect) and selects its element; a screen's node leaves no element
// selected; an element already selected keeps the selection it is in
procedure TLfsUITreeView.SelectNode(Node: TTreeNode);
begin
  if PendScreen(Node) then
    Perform(CM_LFSUISCREENSELECT, 0, 0)
  else if (Node = nil) or (Layout = nil) then
    exit
  else if Node.Parent = nil then
    Layout.ClearSelection
  else if not Layout.IsSelected(Node.Data) then
    Layout.Select(Node.Data);
end;

// A node of another screen than the edited one: that screen and the node's element (nil for the screen's node) made
// the ones CM_LFSUISCREENSELECT shows and selects; false for a node of the edited screen, or none
function TLfsUITreeView.PendScreen(Node: TTreeNode): boolean;
var
  Top: TTreeNode;
begin
  Result := false;
  if Node = nil then exit;
  Top := Node;
  while Assigned(Top.Parent) do
    Top := Top.Parent;
  Result := Top.Data <> CurrentScreen;
  if not Result then exit;
  FPendingScreen := Top.Data;
  if Node.Parent <> nil then FPendingElement := Node.Data else FPendingElement := nil;
end;

// A right click: the node under the mouse selected first (the menu key: the selected node)
procedure TLfsUITreeView.DoContextPopup(MousePos: TPoint; var Handled: Boolean);
var
  Node: TTreeNode;
begin
  if (MousePos.X <> -1) or (MousePos.Y <> -1) then
    begin
      Node := GetNodeAt(MousePos.X, MousePos.Y);
      FFreeClick := Node = nil;
      SelectNode(Node);
    end;
  try
    inherited;
  finally
    FFreeClick := false;
  end;
end;

// The menu of the selected node's kind (Selected: the node right clicked, during a right click); a right click off the
// nodes: the screens'
function TLfsUITreeView.GetPopupMenu: TPopupMenu;
begin
  if FFreeClick or (Selected = nil) or (Selected.Parent = nil) then
    Result := FScreenPopupMenu
  else
    Result := FElementPopupMenu;
  if Result = nil then Result := inherited GetPopupMenu;
end;

// The screen whose layout is Layout (the screen edited); nil for none
function TLfsUITreeView.CurrentScreen: TLfsUIScreen;
begin
  if Assigned(FProject) then Result := FProject.Edited else Result := nil;
end;

function TLfsUITreeView.ScreenNode(Screen: TLfsUIScreen): TTreeNode;
begin
  Result := Items.GetFirstNode;
  while Assigned(Result) and (Result.Data <> Screen) do
    Result := Result.GetNextSibling;
end;

// Data and parent's Data of every node, in their order: each screen's node and the elements under
// it
procedure TLfsUITreeView.GetNodeData(Datas, Parents: TList);

  procedure AddScreen(Screen: TLfsUIScreen);
  var
    Elements: TList;
    i: Integer;
    Element: TLfsUIElement;
  begin
    Datas.Add(Screen);
    Parents.Add(nil);
    Elements := TList.Create;
    try
      Screen.Source.GetElements(Elements, true);
      for i := 0 to Elements.Count - 1 do
        begin
          Element := Elements[i];
          Datas.Add(Element);
          if Element.Parent = Screen.Source.Root then Parents.Add(Screen) else Parents.Add(Element.Parent);
        end;
    finally
      Elements.Free;
    end;
  end;

var
  i: Integer;
begin
  if Assigned(FProject) then
    for i := 0 to FProject.Screens.Count - 1 do
      AddScreen(FProject.Screens[i]);
end;

procedure TLfsUITreeView.CreateParams(var Params: TCreateParams);
const
  TVS_NOHSCROLL = $8000;
begin
  inherited;
  Params.Style := Params.Style or TVS_NOHSCROLL or TVS_INFOTIP;
end;

procedure TLfsUITreeView.CreateWnd;
begin
  inherited;
  if not (csDesigning in ComponentState) then UpdateItems;
end;

// The texts fitted to the new width (a vertical scroll bar shown or hidden changes it too)
procedure TLfsUITreeView.Resize;
begin
  inherited;
  if HandleAllocated and not (csDesigning in ComponentState) then UpdateTexts;
end;

// Nodes now shown: their texts fitted (a node under a closed one has no place to fit to)
procedure TLfsUITreeView.Expand(Node: TTreeNode);
begin
  inherited;
  UpdateTexts;
end;

procedure TLfsUITreeView.DocumentChange(Sender: TObject);
begin
  if HandleAllocated then UpdateItems;
end;

procedure TLfsUITreeView.DocumentSelectionChange(Sender: TObject);
begin
  SyncSelection;
end;

procedure TLfsUITreeView.UpdateItems;
var
  Datas, Parents, Expanded: TList;
  Node: TTreeNode;
  i: Integer;
  Same: boolean;
  Screen: TLfsUIScreen;

  procedure AddNodes(ParentNode: TTreeNode; Parent: TLfsUIElement);
  var
    i: Integer;
  begin
    for i := 0 to Parent.ChildCount - 1 do
      AddNodes(Items.AddChildObject(ParentNode, '', Parent.Children[i]), Parent.Children[i]);
  end;

begin
  Datas := TList.Create;
  Parents := TList.Create;
  Expanded := TList.Create;
  try
    GetNodeData(Datas, Parents);
    // The same nodes in the same places: only the texts change
    Same := Items.Count = Datas.Count;
    Node := Items.GetFirstNode;
    i := 0;
    while Same and Assigned(Node) do
      begin
        if Node.Parent = nil then
          Same := (Node.Data = Datas[i]) and (Parents[i] = nil)
        else
          Same := (Node.Data = Datas[i]) and (Node.Parent.Data = Parents[i]);
        Node := Node.GetNext;
        Inc(i);
      end;
    if not Same then
      begin
        // The screens' nodes keep whether they were open
        Node := Items.GetFirstNode;
        while Assigned(Node) do
          begin
            if Node.Expanded then Expanded.Add(Node.Data);
            Node := Node.GetNextSibling;
          end;
        FSyncing := true;
        Items.BeginUpdate;
        try
          Items.Clear;
          if Assigned(FProject) then
            for i := 0 to FProject.Screens.Count - 1 do
              begin
                Screen := FProject.Screens[i];
                Node := Items.AddChildObject(nil, '', Screen);
                AddNodes(Node, Screen.Source.Root);
                if Expanded.IndexOf(Screen) >= 0 then Node.Expand(true);
              end;
        finally
          Items.EndUpdate;
          FSyncing := false;
        end;
      end;
  finally
    Expanded.Free;
    Parents.Free;
    Datas.Free;
  end;
  UpdateTexts;
  // Another layout (the same nodes): its selection shown
  if not Same or (Layout <> FShownLayout) then SyncSelection;
  FShownLayout := Layout;
end;

// Node's image (its screen's or its element kind's) and its text fitted to its row, each set when it changed. Set
// outside Items.BeginUpdate: Delphi 7's EndUpdate does not repaint them. The image first: the text is fitted to where
// it starts
procedure TLfsUITreeView.UpdateNode(Node: TTreeNode);
const
  KindImages: array[TLfsUIElementKind] of Integer = (1, 2, 3, 4);
var
  Image: Integer;
  Fitted: string;
begin
  if Node.Parent <> nil then Image := FImages[KindImages[TLfsUIElement(Node.Data).Kind]] else Image := FImages[0];
  if Node.ImageIndex <> Image then
    begin
      Node.ImageIndex := Image;
      Node.SelectedIndex := Image;
    end;
  Fitted := FitText(Node, NodeText(Node));
  if Node.Text <> Fitted then Node.Text := Fitted;
end;

// Text as it fits Node's row, from its text's left to the tree's right edge: cut with '...' when it is wider; as it
// is for a node not shown (under a closed node)
function TLfsUITreeView.FitText(Node: TTreeNode; const Text: string): string;
const
  Dots = '...';
var
  R: TRect;
  Room, Lo, Hi, Mid: Integer;
begin
  Result := Text;
  R := Node.DisplayRect(true);
  if IsRectEmpty(R) then exit;
  Canvas.Font := Font;
  // The row's padding around its text: what its rectangle holds beyond the text it shows now
  Room := ClientWidth - R.Left - (R.Right - R.Left - Canvas.TextWidth(Node.Text));
  if Canvas.TextWidth(Text) <= Room then exit;
  // The most characters that fit with the dots
  Lo := 0;
  Hi := Length(Text);
  while Lo < Hi do
    begin
      Mid := (Lo + Hi + 1) div 2;
      if Canvas.TextWidth(Copy(Text, 1, Mid) + Dots) <= Room then Lo := Mid else Hi := Mid - 1;
    end;
  Result := TrimRight(Copy(Text, 1, Lo)) + Dots;
end;

// Node's whole text (its element's title, its screen's name or OnScreenText's): what the node shows when it fits
function TLfsUITreeView.NodeText(Node: TTreeNode): string;
begin
  if Node.Parent <> nil then
    Result := TLfsUIElement(Node.Data).Title
  else
    begin
      Result := TLfsUIScreen(Node.Data).DisplayName;
      if Assigned(FOnScreenText) then FOnScreenText(Self, TLfsUIScreen(Node.Data), Result);
    end;
end;

procedure TLfsUITreeView.UpdateTexts;
var
  Node: TTreeNode;
begin
  Node := Items.GetFirstNode;
  while Assigned(Node) do
    begin
      UpdateNode(Node);
      Node := Node.GetNext;
    end;
end;

// The tip of a node whose text ends with '...' (TVS_INFOTIP): its whole text; none for a node shown whole
procedure TLfsUITreeView.CNNotify(var Message: TWMNotify);
var
  Node: TTreeNode;
  Tip: string;
  Len: Integer;
begin
  if Message.NMHdr^.code <> {$IFDEF UNICODE} TVN_GETINFOTIPW {$ELSE} TVN_GETINFOTIPA {$ENDIF} then
    begin
      inherited;
      exit;
    end;
  with {$IFDEF UNICODE} PNMTVGetInfoTipW {$ELSE} PNMTVGetInfoTipA {$ENDIF}(Message.NMHdr)^ do
    begin
      Tip := '';
      Node := Items.GetNode(hItem);
      if Assigned(Node) then
        begin
          Tip := NodeText(Node);
          if Tip = Node.Text then Tip := '';
        end;
      Len := Length(Tip);
      if Len > cchTextMax - 1 then Len := cchTextMax - 1;
      Move(PChar(Tip)^, pszText^, Len * SizeOf(Char));
      pszText[Len] := #0;
    end;
end;

procedure TLfsUITreeView.SyncSelection;
var
  Nodes: TList;
  Node: TTreeNode;
begin
  if (Layout = nil) or not HandleAllocated then exit;
  Nodes := TList.Create;
  FSyncing := true;
  try
    Node := Items.GetFirstNode;
    while Assigned(Node) do
      begin
        if (Node.Parent <> nil) and Layout.IsSelected(Node.Data) then Nodes.Add(Node);
        Node := Node.GetNext;
      end;
    // Nothing selected: the screen edited
    if Nodes.Count = 0 then
      begin
        Node := ScreenNode(CurrentScreen);
        if Assigned(Node) then Nodes.Add(Node);
      end;
    if Nodes.Count = 0 then
      begin
        ClearSelection;
        Selected := nil;
      end
    else
      begin
        Select(Nodes);
        TTreeNode(Nodes[0]).MakeVisible;
      end;
  finally
    FSyncing := false;
    Nodes.Free;
  end;
end;

// The screen of a node selected, if it is still one of the project's screens, shown (OnScreenSelect) and its
// element selected
procedure TLfsUITreeView.CMScreenSelect(var Message: TMessage);
var
  Screen: TLfsUIScreen;
  Element: TLfsUIElement;
  i: Integer;
begin
  Screen := FPendingScreen;
  Element := FPendingElement;
  FPendingScreen := nil;
  FPendingElement := nil;
  if (Screen = nil) or (FProject = nil) then exit;
  for i := 0 to FProject.Screens.Count - 1 do
    if FProject.Screens[i] = Screen then
      begin
        FProject.Edited := Screen;
        if Assigned(FOnScreenSelect) then FOnScreenSelect(Self, Screen);
        if Assigned(Element) and (Layout = Screen.Source) then Layout.Select(Element);
        exit;
      end;
end;

// The nodes selected in the tree become the layout's selection (the screen selects none); a node
// of another screen has the program show that screen (OnScreenSelect) and selects it there
procedure TLfsUITreeView.Change(Node: TTreeNode);
var
  Elements: TList;
  i: Integer;
begin
  inherited;
  if FSyncing or (csDestroying in ComponentState) then exit;
  // Showing the screen makes the nodes again: not during the tree's notification
  if PendScreen(Node) then
    begin
      PostMessage(Handle, CM_LFSUISCREENSELECT, 0, 0);
      exit;
    end;
  if Layout = nil then exit;
  Elements := TList.Create;
  try
    for i := 0 to Integer(SelectionCount) - 1 do
      if Selections[i].Parent <> nil then Elements.Add(Selections[i].Data);
    Layout.SelectList(Elements);
  finally
    Elements.Free;
  end;
end;

end.