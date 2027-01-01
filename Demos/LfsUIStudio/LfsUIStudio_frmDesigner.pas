{**********************************************************}
{                                                          }
{     LfsUI Studio                                         }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the GNU General Public License,       }
{     version 3 or later: see LICENSE.txt                  }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIStudio_frmDesigner;

// The designer: the project's screens edited, in the studio's window in the place of the editor and its debug panes
// (View > Screen designer switches between them: TfrmMain.ShowDesigner), hidden when the project closes.
// - The tree of the screens, each with its elements (a click on another screen edits it), the inspector (the
//   selected elements' properties, or the edited screen's name, kind, command and AutoShow while none is selected)
//   and the design surface, all linked to the studio's project (frmMain.LfsUIProject1) and showing its Edited screen.
// - Its tool bar holds the tools, Align, the zoom, the local preview, the view's options and a new screen; the
//   right-click menus of the surface and the tree the rest (the clipboard, order, group, the screens' commands). The
//   studio's Edit menu goes to the editing actions here while it is shown (TfrmMain.DesignersOwn). Its actions' keys work
//   while the focus is in it (TfrmMain.IsShortCut); its images are the studio's (frmMain.ImageList1).
// - The studio's status bar shows its Status: the selection, the button IDs that clash with the screens shown with the
//   one edited (its overlays: those screens' IDs are reserved in its layout, their layouts drawn under it), and the
//   unit under the mouse.
// - The tree's width, the inspector's height, Show IDs, the snapping and the screen's shape are kept in the studio's
//   settings.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, StdCtrls, ExtCtrls, Menus, ComCtrls, ActnList,
  ToolWin, Dialogs, IniFiles, Math, LfsTypes, LfsUI, LfsUILayout, LfsUIDraw, LfsUIDesigner, LfsUIInspector, LfsUITreeView, LfsSplitPanel,
  LfsUIProject, LfsUI_Common, LfsUIStudio_frmMain, LfsControls;

type
  TfrmDesigner = class(TfrmPart)
    Panel1: TLfsSplitPanel;
    pnlLeft: TLfsSplitPanel;
    pnlTree: TLfsSplitPanel;
    pnlInspector: TLfsSplitPanel;
    pnlDesigner: TLfsSplitPanel;
    LfsUITreeView1: TLfsUITreeView;
    LfsUIInspector1: TLfsUIInspector;
    ActionList1: TActionList;
    actUndo: TAction;
    actRedo: TAction;
    actCut: TAction;
    actCopy: TAction;
    actPaste: TAction;
    actDelete: TAction;
    actSelectAll: TAction;
    actAlign: TAction;
    actBringToFront: TAction;
    actSendToBack: TAction;
    actGroup: TAction;
    actUngroup: TAction;
    actToolSelect: TAction;
    actToolPanel: TAction;
    actToolButton: TAction;
    actToolText: TAction;
    actShowIDs: TAction;
    actSnapToGrid: TAction;
    actSnapLines: TAction;
    actAspectAuto: TAction;
    actAspect43: TAction;
    actAspect1610: TAction;
    actAspect169: TAction;
    actAspect219: TAction;
    actZoomIn: TAction;
    actZoomOut: TAction;
    actZoomFit: TAction;
    actLocalPreview: TAction;
    actScreenNew: TAction;
    actScreenDuplicate: TAction;
    actScreenDelete: TAction;
    actScreenUp: TAction;
    actScreenDown: TAction;
    actScreenImport: TAction;
    actScreenExport: TAction;
    PopupMenu1: TPopupMenu;
    popAddElement: TMenuItem;
    popAddPanel: TMenuItem;
    popAddButton: TMenuItem;
    popAddText: TMenuItem;
    N1: TMenuItem;
    popCut: TMenuItem;
    popCopy: TMenuItem;
    popPaste: TMenuItem;
    popDelete: TMenuItem;
    popSelectAll: TMenuItem;
    N2: TMenuItem;
    popAlign: TMenuItem;
    N3: TMenuItem;
    N8: TMenuItem;
    popFreeIDs: TMenuItem;
    actFreeIDs: TAction;
    popBringToFront: TMenuItem;
    popSendToBack: TMenuItem;
    N4: TMenuItem;
    popGroup: TMenuItem;
    popUngroup: TMenuItem;
    popScreens: TPopupMenu;
    popScreenNew: TMenuItem;
    popScreenDuplicate: TMenuItem;
    popScreenDelete: TMenuItem;
    N5: TMenuItem;
    popScreenUp: TMenuItem;
    popScreenDown: TMenuItem;
    N6: TMenuItem;
    popScreenImport: TMenuItem;
    popScreenSaveAs: TMenuItem;
    popAspect: TPopupMenu;
    popAspectAuto: TMenuItem;
    popAspect43: TMenuItem;
    popAspect1610: TMenuItem;
    popAspect169: TMenuItem;
    popAspect219: TMenuItem;
    dlgImport: TOpenDialog;
    dlgExport: TSaveDialog;
    N7: TMenuItem;
    Panel2: TPanel;
    ToolBar1: TToolBar;
    tbScreenNew: TToolButton;
    tbSep1: TToolButton;
    tbZoomIn: TToolButton;
    tbZoomOut: TToolButton;
    tbZoomFit: TToolButton;
    tbSep2: TToolButton;
    tbScreenShape: TToolButton;
    tbSep4: TToolButton;
    tbLocalPreview: TToolButton;
    tbSep6: TToolButton;
    tbShowIDs: TToolButton;
    tbSnapToGrid: TToolButton;
    tbSnapLines: TToolButton;
    tbAlign: TToolButton;
    tbSep3: TToolButton;
    tbToolSelect: TToolButton;
    tbToolPanel: TToolButton;
    tbToolButton: TToolButton;
    tbToolText: TToolButton;
    LfsUIDesigner1: TLfsUIDesigner;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure actUndoExecute(Sender: TObject);
    procedure actRedoExecute(Sender: TObject);
    procedure actClipboardExecute(Sender: TObject);
    procedure actDeleteExecute(Sender: TObject);
    procedure actAlignExecute(Sender: TObject);
    procedure actOrderExecute(Sender: TObject);
    procedure actGroupExecute(Sender: TObject);
    procedure actToolExecute(Sender: TObject);
    procedure actFreeIDsExecute(Sender: TObject);
    procedure actShowIDsExecute(Sender: TObject);
    procedure actSnapExecute(Sender: TObject);
    procedure actAspectExecute(Sender: TObject);
    procedure actZoomExecute(Sender: TObject);
    procedure actLocalPreviewExecute(Sender: TObject);
    procedure actScreenNewExecute(Sender: TObject);
    procedure actScreenDuplicateExecute(Sender: TObject);
    procedure actScreenDeleteExecute(Sender: TObject);
    procedure actScreenMoveExecute(Sender: TObject);
    procedure actScreenImportExecute(Sender: TObject);
    procedure actScreenExportExecute(Sender: TObject);
    procedure tbScreenShapeClick(Sender: TObject);
    procedure TreeScreenSelect(Sender: TObject; Screen: TLfsUIScreen);
    procedure TreeScreenText(Sender: TObject; Screen: TLfsUIScreen; var Text: string);
    procedure InspectorSuggest(Sender: TObject; Prop: TLfsUIProperty; Items: TStrings);
    procedure InspectorScreenChange(Sender: TObject);
    procedure DesignerEdit(Sender: TObject);
    procedure DesignerPointer(Sender: TObject; const P: TPoint; Inside: boolean);
  private
    FPointer: string; // the unit under the mouse, '' with it elsewhere
    FLayout: TWindowLayout; // the tree's width and the inspector's height
    function Project: TLfsUIProject;
    function EditedScreen: TLfsUIScreen;
    function EditedLayout: TLfsUILayout;
    function FocusedEdit: TCustomEdit;
    procedure UpdateShownWith;
    procedure ScreenAdded(Screen: TLfsUIScreen);
    procedure InspectorHandler(Sender: TObject; Prop: TLfsUIProperty; var Value: string);
  protected
    procedure ReadSettings(Ini: TCustomIniFile); override;
  public
    procedure SaveSettings(Ini: TCustomIniFile); override;
    // A project open or not: the surface out of the preview, the tree of its screens
    procedure ProjectChanged(Open: boolean); override;
    // Another screen edited (the project's Edited): the pointer again, the screens shown with it
    procedure ScreenSelected;
    // The screens were added, removed, renamed or moved: the tree shows them again
    procedure ScreensChanged;
    // What the studio's status bar shows of it
    function Status: string;
  end;

var
  frmDesigner: TfrmDesigner;

implementation

uses
  ThemeUi, LfsDialogs, LfsUIStudio_frmAlign;

{$R *.dfm}

// Destroyed before the main form, whose closing still reaches this one (disconnecting, idle updates)
procedure TfrmDesigner.FormDestroy(Sender: TObject);
begin
  frmDesigner := nil;
end;

// In the studio's window; the views on its project (the tool bar, the actions, the menus and the tree have the studio's
// images from the form file: frmMain.ImageList1)
procedure TfrmDesigner.FormCreate(Sender: TObject);
begin
  Parent := frmMain.pnlViews;
  Align := alClient;
  LfsUIDesigner1.Project := Project;
  LfsUIInspector1.Project := Project;
  LfsUIInspector1.OnHandler := InspectorHandler;
  LfsUIInspector1.OnScreenRename := frmMain.ScreenRenamed;
  LfsUITreeView1.Project := Project;
end;

procedure TfrmDesigner.ReadSettings(Ini: TCustomIniFile);
var
  i: Integer;
begin
  FLayout := TWindowLayout.Create(Self, ['TreeWidth', 'InspectorHeight'], [pnlLeft, pnlInspector], false);
  FLayout.Read(Ini);
  LfsUIDesigner1.ShowIDs := Ini.ReadBool(Name, 'ShowIDs', LfsUIDesigner1.ShowIDs);
  LfsUIDesigner1.SnapToGrid := Ini.ReadBool(Name, 'SnapToGrid', LfsUIDesigner1.SnapToGrid);
  LfsUIDesigner1.SnapLines := Ini.ReadBool(Name, 'SnapLines', LfsUIDesigner1.SnapLines);
  i := Ini.ReadInteger(Name, 'Screen', Ord(LfsUIDesigner1.AspectRatio));
  if (i >= Ord(Low(TLfsUIAspectRatio))) and (i <= Ord(High(TLfsUIAspectRatio))) then
    LfsUIDesigner1.AspectRatio := TLfsUIAspectRatio(i);
end;

procedure TfrmDesigner.SaveSettings(Ini: TCustomIniFile);
begin
  FLayout.Write(Ini);
  Ini.WriteBool(Name, 'ShowIDs', LfsUIDesigner1.ShowIDs);
  Ini.WriteBool(Name, 'SnapToGrid', LfsUIDesigner1.SnapToGrid);
  Ini.WriteBool(Name, 'SnapLines', LfsUIDesigner1.SnapLines);
  Ini.WriteInteger(Name, 'Screen', Ord(LfsUIDesigner1.AspectRatio));
end;

procedure TfrmDesigner.ProjectChanged(Open: boolean);
begin
  LfsUIDesigner1.Preview := false;
  ScreensChanged;
end;

function TfrmDesigner.Project: TLfsUIProject;
begin
  Result := frmMain.LfsUIProject1;
end;

// The screen edited and its layout (nil for none)
function TfrmDesigner.EditedScreen: TLfsUIScreen;
begin
  Result := Project.Edited;
end;

function TfrmDesigner.EditedLayout: TLfsUILayout;
begin
  Result := Project.Layout;
end;

// The focused text box (the inspector's editor), which takes the edit commands. The focus is the studio's window's:
// this form has no ActiveControl
function TfrmDesigner.FocusedEdit: TCustomEdit;
begin
  if (Screen.ActiveControl is TCustomEdit) and ContainsControl(Screen.ActiveControl) then
    Result := TCustomEdit(Screen.ActiveControl)
  else
    Result := nil;
end;

// The selection, the button IDs that clash with the screens shown with this one, the unit under the mouse: last, as it
// changes all the time
function TfrmDesigner.Status: string;
const
  Gap = '     ';
begin
  Result := '';
  if EditedLayout = nil then exit;
  Result := EditedLayout.SelectionSummary;
  if EditedLayout.Clashes > 0 then Result := Result + Gap + Format('ID clashes: %d', [EditedLayout.Clashes]);
  if FPointer <> '' then Result := Result + Gap + FPointer;
end;

procedure TfrmDesigner.ScreenSelected;
begin
  LfsUIDesigner1.Tool := dtSelect;
  UpdateShownWith;
end;

procedure TfrmDesigner.ScreensChanged;
begin
  LfsUITreeView1.UpdateItems;
end;

// The screens that can be on LFS's screen with the one edited: with a menu every overlay, with an overlay every other
// screen. Their IDs are reserved in its layout (new and pasted elements leave them out, those that have one are
// marked); the overlays are drawn under it.
procedure TfrmDesigner.UpdateShownWith;
var
  i: Integer;
  Other: TLfsUIScreen;
  IDs: TLfsUIClickIDs;
  Overlays: TList;
begin
  if EditedScreen = nil then exit;
  IDs := [];
  Overlays := TList.Create;
  try
    for i := 0 to Project.Screens.Count - 1 do
      begin
        Other := Project.Screens[i];
        if (Other = EditedScreen) or (EditedScreen.Kind = skMenu) and (Other.Kind = skMenu) then continue;
        IDs := IDs + Other.Source.UsedIDs;
        if Other.Kind = skOverlay then Overlays.Add(Other.Source);
      end;
    EditedLayout.Reserved := IDs;
    LfsUIDesigner1.SetBackgrounds(Overlays);
  finally
    Overlays.Free;
  end;
  frmMain.UpdateMessage;
end;

{ The views' events }

// A screen's node: its name, kind, command and AutoShow
procedure TfrmDesigner.TreeScreenText(Sender: TObject; Screen: TLfsUIScreen; var Text: string);
begin
  Text := Screen.DisplayName + '  (' + LfsUIScreenKindNames[Screen.Kind];
  if Screen.Command <> '' then Text := Text + ', /i ' + Screen.Command;
  if Screen.AutoShow then Text := Text + ', at start';
  Text := Text + ')';
end;

// A node of another screen: that screen edited
procedure TfrmDesigner.TreeScreenSelect(Sender: TObject; Screen: TLfsUIScreen);
begin
  frmMain.SelectScreen(Screen);
end;

const
  // How the functions of a click and of a text typed are named, by convention, and what they are given
  HandlerSuffixes: array[boolean] of string = ('Click', 'Typed');
  HandlerParams: array[boolean] of string = ('ucid, clickId, cflags', 'ucid, clickId, cflags, text');

// The actions a click or a text can take: the script's functions, the screens, back, close and the values
procedure TfrmDesigner.InspectorSuggest(Sender: TObject; Prop: TLfsUIProperty; Items: TStrings);
begin
  frmMain.GetHandlers(HandlerSuffixes[Prop = upOnType], Items);
  Project.GetActionSuggestions(Prop = upOnType, Items);
end;

// A name for the function of Element: its text as one word ('Say hello': sayHello), or its kind and ID when the text has
// no letters to take (placeholders and other alphabets are left out), and Suffix
function HandlerName(Element: TLfsUIElement; const Suffix: string): string;
var
  Text: string;
  i, Depth: Integer;
  Start: boolean;
begin
  Result := '';
  Text := LfsColorless(Element.Text);
  Depth := 0;
  Start := false;
  for i := 1 to Length(Text) do
    begin
      if Text[i] = '{' then Inc(Depth);
      if (Depth = 0) and (LfsCharIn(Text[i], ['A'..'Z', 'a'..'z']) or (Result <> '') and LfsIsDigit(Text[i])) then
        begin
          if Result = '' then Result := LowerCase(Text[i])
          else if Start then Result := Result + UpperCase(Text[i])
          else Result := Result + Text[i];
          Start := false;
        end
      else
        Start := true;
      if (Text[i] = '}') and (Depth > 0) then Dec(Depth);
    end;
  if Result = '' then Result := LfsUIElementKindNames[Element.Kind] + IntToStr(Element.ClickID);
  Result := Result + Suffix;
end;

// The function the handler calls, in the script; without a handler one of the element's own is made and set. A handler
// of actions alone (goto:, close) stays as it is
procedure TfrmDesigner.InspectorHandler(Sender: TObject; Prop: TLfsUIProperty; var Value: string);
var
  Elements: TList;
  Name: string;
  Typed: boolean;
begin
  Typed := Prop = upOnType;
  Name := Project.ActionMethod(Value);
  if Value = '' then
    begin
      Elements := TList.Create;
      try
        EditedLayout.GetSelectedMembers(Elements);
        if Elements.Count = 0 then exit;
        Name := HandlerName(Elements[0], HandlerSuffixes[Typed]);
      finally
        Elements.Free;
      end;
    end;
  if Name = '' then exit;
  frmMain.OpenHandler(Name, HandlerParams[Typed], Value = '');
  if Value = '' then Value := Name;
end;

// The edited screen's name, kind, command or AutoShow set in the inspector: the kind decides the screens shown with
// it, the name the tree's text
procedure TfrmDesigner.InspectorScreenChange(Sender: TObject);
begin
  frmMain.ScreensChanged;
  UpdateShownWith;
end;

procedure TfrmDesigner.DesignerEdit(Sender: TObject);
begin
  LfsUIInspector1.EditText(upText);
end;

procedure TfrmDesigner.DesignerPointer(Sender: TObject; const P: TPoint; Inside: boolean);
begin
  if Inside then FPointer := Format('%d, %d', [P.X, P.Y]) else FPointer := '';
  frmMain.UpdateMessage;
end;

{ Actions }

// Typing in the text box Edit not yet applied, which Undo takes back there (none: false)
function TypingToUndo(Edit: TCustomEdit): boolean;
begin
  Result := Assigned(Edit) and Edit.Modified and Edit.CanUndo;
end;

// Of actions told apart by their Tag, the one whose Tag is Value is checked
procedure CheckByTag(const Actions: array of TAction; Value: Integer);
var
  i: Integer;
begin
  for i := 0 to High(Actions) do
    Actions[i].Checked := Actions[i].Tag = Value;
end;

// Each action as it is updated (one at a time: its Enabled set once per pass). No changes from elsewhere while the
// mouse drags the layout; Delete off in a text box, so that the Del key reaches it.
procedure TfrmDesigner.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
var
  Layout: TLfsUILayout;
  Edit: TCustomEdit;
  Selected, Idle, Changeable, Value: boolean;
begin
  Handled := true;
  // The form is still being built
  if LfsUIDesigner1 = nil then exit;
  Layout := EditedLayout;
  Edit := FocusedEdit;
  Selected := Assigned(Layout) and (Layout.SelectedCount > 0);
  Changeable := Assigned(Layout) and not Project.ReadOnly;
  Idle := Changeable and not LfsUIDesigner1.Dragging;
  if Action = actUndo then
    Value := Idle and (Layout.CanUndo or TypingToUndo(Edit))
  else if Action = actRedo then
    Value := Idle and Layout.CanRedo
  else if Action = actCut then
    Value := Idle and (Selected or Assigned(Edit))
  else if Action = actCopy then
    Value := Selected or Assigned(Edit)
  else if Action = actPaste then
    Value := Idle and (Layout.CanPaste or Assigned(Edit))
  else if Action = actDelete then
    Value := Idle and Selected and (Edit = nil)
  else if Action = actSelectAll then
    Value := Assigned(Layout) and ((Layout.Count > 0) or Assigned(Edit))
  else if (Action = actAlign) or (Action = actBringToFront) or (Action = actSendToBack) then
    Value := Idle and Selected
  else if Action = actGroup then
    Value := Idle and Layout.CanGroup
  else if Action = actUngroup then
    Value := Idle and Layout.HasSelected(ekGroup)
  else if Action = actFreeIDs then
    Value := Idle and (Layout.Clashes > 0)
  else if (Action = actToolSelect) or (Action = actToolPanel) or (Action = actToolButton) or (Action = actToolText) then
    begin
      Value := Changeable or Assigned(Layout) and (Action = actToolSelect);
      CheckByTag([actToolSelect, actToolPanel, actToolButton, actToolText], Ord(LfsUIDesigner1.Tool));
    end
  else if Action = actShowIDs then
    begin
      Value := true;
      actShowIDs.Checked := LfsUIDesigner1.ShowIDs;
    end
  else if (Action = actSnapToGrid) or (Action = actSnapLines) then
    begin
      Value := true;
      actSnapToGrid.Checked := LfsUIDesigner1.SnapToGrid;
      actSnapLines.Checked := LfsUIDesigner1.SnapLines;
    end
  else if (Action = actAspectAuto) or (Action = actAspect43) or (Action = actAspect1610) or (Action = actAspect169) or
    (Action = actAspect219) then
    begin
      Value := true;
      CheckByTag([actAspectAuto, actAspect43, actAspect1610, actAspect169, actAspect219], Ord(LfsUIDesigner1.AspectRatio));
    end
  else if Action = actZoomIn then
    Value := LfsUIDesigner1.CanZoomIn
  // Fitted is the furthest out
  else if (Action = actZoomOut) or (Action = actZoomFit) then
    Value := LfsUIDesigner1.CanZoomOut
  else if Action = actLocalPreview then
    begin
      Value := Assigned(Layout) and not LfsUIDesigner1.Dragging;
      actLocalPreview.Checked := LfsUIDesigner1.Preview;
    end
  else if (Action = actScreenNew) or (Action = actScreenDuplicate) or (Action = actScreenImport) then
    Value := Changeable
  else if Action = actScreenDelete then
    Value := Idle and (Project.Screens.Count > 1)
  else if Action = actScreenUp then
    Value := Idle and (EditedScreen.Index > 0)
  else if Action = actScreenDown then
    Value := Idle and (EditedScreen.Index < Project.Screens.Count - 1)
  else
    Value := Assigned(Layout);
  (Action as TAction).Enabled := Value;
end;

procedure TfrmDesigner.actUndoExecute(Sender: TObject);
var
  Edit: TCustomEdit;
begin
  // Typing not yet applied is undone in its text box
  Edit := FocusedEdit;
  if TypingToUndo(Edit) then
    Edit.Undo
  else
    EditedLayout.Undo;
end;

procedure TfrmDesigner.actRedoExecute(Sender: TObject);
begin
  EditedLayout.Redo;
end;

// Cut, Copy, Paste and Select all: on the focused text box, else on the layout
procedure TfrmDesigner.actClipboardExecute(Sender: TObject);
var
  Edit: TCustomEdit;
begin
  Edit := FocusedEdit;
  if Sender = actCut then
    if Assigned(Edit) then Edit.CutToClipboard else EditedLayout.CutToClipboard
  else if Sender = actCopy then
    if Assigned(Edit) then Edit.CopyToClipboard else EditedLayout.CopyToClipboard
  else if Sender = actPaste then
    begin
      if Assigned(Edit) then
        Edit.PasteFromClipboard
      else if not EditedLayout.PasteFromClipboard then
        frmMain.Log('The clipboard holds no layout', []);
    end
  else if Assigned(Edit) then
    Edit.SelectAll
  else
    EditedLayout.SelectAll;
end;

procedure TfrmDesigner.actDeleteExecute(Sender: TObject);
begin
  EditedLayout.DeleteSelection;
end;

procedure TfrmDesigner.actAlignExecute(Sender: TObject);
begin
  with TfrmAlign.Create(Self) do
    try
      if ShowModal = mrOk then Execute(EditedLayout);
    finally
      Free;
    end;
end;

// Bring to front and Send to back
procedure TfrmDesigner.actOrderExecute(Sender: TObject);
begin
  if Sender = actBringToFront then
    EditedLayout.BringSelectionToFront
  else
    EditedLayout.SendSelectionToBack;
end;

// Group and Ungroup
procedure TfrmDesigner.actGroupExecute(Sender: TObject);
begin
  if Sender = actGroup then
    EditedLayout.GroupSelection
  else
    EditedLayout.UngroupSelection;
end;

// The tool is the action's Tag (TLfsUIDesignerTool); a tool ends the local preview
procedure TfrmDesigner.actToolExecute(Sender: TObject);
begin
  LfsUIDesigner1.Preview := false;
  LfsUIDesigner1.Tool := TLfsUIDesignerTool((Sender as TAction).Tag);
  if LfsUIDesigner1.CanFocus then LfsUIDesigner1.SetFocus;
end;

// Free IDs for the elements that have one of a screen shown with this one. The numbers in the script and the test stay,
// as they may mean the other screen's button: the lines with them are listed
procedure TfrmDesigner.actFreeIDsExecute(Sender: TObject);
var
  Changes: TStringList;
  i: Integer;
begin
  Changes := TStringList.Create;
  try
    EditedLayout.FreeClashes(Changes);
    for i := 0 to Changes.Count - 1 do
      frmMain.Log('%s: the element with the ID %s has %s now',
        [EditedScreen.DisplayName, Changes.Names[i], Changes.Values[Changes.Names[i]]]);
    for i := 0 to Changes.Count - 1 do
      frmMain.ListIDUses(StrToInt(Changes.Names[i]));
  finally
    Changes.Free;
  end;
end;

procedure TfrmDesigner.actShowIDsExecute(Sender: TObject);
begin
  LfsUIDesigner1.ShowIDs := not LfsUIDesigner1.ShowIDs;
end;

// Snap to grid and Snap lines
procedure TfrmDesigner.actSnapExecute(Sender: TObject);
begin
  if Sender = actSnapToGrid then
    LfsUIDesigner1.SnapToGrid := not LfsUIDesigner1.SnapToGrid
  else
    LfsUIDesigner1.SnapLines := not LfsUIDesigner1.SnapLines;
end;

// The screen shape is the action's Tag (TLfsUIAspectRatio)
procedure TfrmDesigner.actAspectExecute(Sender: TObject);
begin
  LfsUIDesigner1.AspectRatio := TLfsUIAspectRatio((Sender as TAction).Tag);
end;

// The screen shape's button: its menu, whichever part of it is clicked
procedure TfrmDesigner.tbScreenShapeClick(Sender: TObject);
begin
  tbScreenShape.CheckMenuDropdown;
end;

// Zoom in, out (the action's Tag 1, 2) or to fit (0)
procedure TfrmDesigner.actZoomExecute(Sender: TObject);
begin
  case (Sender as TAction).Tag of
    1: LfsUIDesigner1.ZoomIn;
    2: LfsUIDesigner1.ZoomOut;
  else
    LfsUIDesigner1.ZoomToFit;
  end;
end;

// The surface shows the layout as LFS does, without grid, outlines, IDs or selection
procedure TfrmDesigner.actLocalPreviewExecute(Sender: TObject);
begin
  LfsUIDesigner1.Preview := not LfsUIDesigner1.Preview;
end;

{ Screens }

// Screens were added: the tree shows them, Screen (the last one added) edited
procedure TfrmDesigner.ScreenAdded(Screen: TLfsUIScreen);
begin
  frmMain.ScreensChanged;
  frmMain.SelectScreen(Screen);
end;

// A new screen, named Screen (Screen2...), edited: its settings are the inspector's while none of its elements is
// selected
procedure TfrmDesigner.actScreenNewExecute(Sender: TObject);
var
  Screen: TLfsUIScreen;
begin
  Screen := Project.Screens.AddNamed('Screen');
  ScreenAdded(Screen);
end;

// A copy of the screen's layout and kind, under a name of its own (and no command)
procedure TfrmDesigner.actScreenDuplicateExecute(Sender: TObject);
var
  Screen: TLfsUIScreen;
begin
  Screen := Project.Screens.AddNamed(EditedScreen.Name);
  Screen.Kind := EditedScreen.Kind;
  Screen.Source.Assign(EditedLayout);
  ScreenAdded(Screen);
end;

procedure TfrmDesigner.actScreenDeleteExecute(Sender: TObject);
var
  Screen: TLfsUIScreen;
  i: Integer;
begin
  if Ask(Format('Delete screen %s?', [EditedScreen.DisplayName]), mtConfirmation, [mbYes, mbNo]) <> mrYes then exit;
  // The next screen (the one before for the last) edited before the screen goes
  Screen := EditedScreen;
  i := Screen.Index + 1;
  if i >= Project.Screens.Count then i := Screen.Index - 1;
  frmMain.SelectScreen(Project.Screens[i]);
  Screen.Free;
  frmMain.ScreensChanged;
  UpdateShownWith;
end;

// Up (the action's Tag 0) or down (1): the order of AutoShow and of the tree
procedure TfrmDesigner.actScreenMoveExecute(Sender: TObject);
begin
  EditedScreen.Index := EditedScreen.Index + (Sender as TAction).Tag * 2 - 1;
  frmMain.ScreensChanged;
end;

// Each layout a screen named after its file
procedure TfrmDesigner.actScreenImportExecute(Sender: TObject);
var
  i: Integer;
  Screen: TLfsUIScreen;
begin
  LfsDialogFolder(dlgImport, Project.FileName);
  if not LfsExecute(dlgImport) then exit;
  Screen := nil;
  for i := 0 to dlgImport.Files.Count - 1 do
    Screen := Project.Screens.AddLayoutFile(dlgImport.Files[i]);
  ScreenAdded(Screen);
end;

// A screen's Save as: a copy of its layout goes to the file, the screen stays the project's
procedure TfrmDesigner.actScreenExportExecute(Sender: TObject);
var
  Exported: TLfsUILayout;
begin
  LfsDialogFolder(dlgExport, Project.FileName, EditedScreen.Name);
  if not LfsExecute(dlgExport) then exit;
  Exported := TLfsUILayout.Create(nil);
  try
    Exported.Assign(EditedLayout);
    Exported.SaveToFile(dlgExport.FileName);
  finally
    Exported.Free;
  end;
  frmMain.Log('Saved %s as %s', [EditedScreen.DisplayName, dlgExport.FileName]);
end;

// The selected rows of the inspector, which paints itself, as the theme paints a list's
procedure PaintRow(DC: HDC; const R: TRect; Ground: TColor);
begin
  Painter.Row(DC, R, Ground);
end;

initialization
  if Painter.OwnControls then LfsRowPainter := PaintRow;

end.
