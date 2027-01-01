{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsRegister;

interface

uses
  Classes, DesignIntf, DesignEditors;

type
  // The units a form needs for the parameters of its components' events (EventUnits): the IDE adds only those of the
  // components' classes
  TLfsEventEditor = class(TSelectionEditor)
  public
    procedure RequiresUnits(Proc: TGetStrProc); override;
  end;

  // A double click on a TLfsUIProject opens the list of its screens, on a TLfsUIProjectGroup that of its projects (the
  // collection editor)
  TLfsUIProjectEditor = class(TComponentEditor)
  public
    procedure Edit; override;
    procedure ExecuteVerb(Index: Integer); override;
    function GetVerb(Index: Integer): string; override;
    function GetVerbCount: Integer; override;
  end;

  // TLfsSplitPanel's menu: split it, or take the pane away
  TLfsSplitPanelEditor = class(TDefaultEditor)
  public
    procedure ExecuteVerb(Index: Integer); override;
    function GetVerb(Index: Integer): string; override;
    function GetVerbCount: Integer; override;
  end;

procedure Register;

implementation

// The components' icons, as the palette of each IDE takes them. Here and not in the package, whose file the IDE writes
// anew without the condition
{$IFDEF UNICODE}
{$R LfsComponentsRad.dcr}
{$ELSE}
{$R LfsComponents.dcr}
{$ENDIF}

uses
  ColnEdit,
  InSim, LfsSocket, LfsTypes, LfsGame, LfsRace, LfsRaceMap, LfsCanvas, LfsUI, LfsRadar,
  LfsRace3D, LfsUILayout, LfsUIDesigner, LfsUIInspector, LfsUITreeView, LfsUIProject, LfsUIProjectRunner,
  LfsUIScriptEdit, LfsSqlite, LfsGameEmulator, LfsUIProjectTester, LfsGameRecorder,
  LfsGamePlayer, LfsTimeline, LfsScreenView, LfsLogView, LfsSplitPanel;

const
  // Those of a descendant too
  EventUnits: array[0..7] of record
    Component: TComponentClass;
    Units: string; // with commas between
  end = (
    (Component: TLfsBaseGame; Units: 'InSim,LfsOutSim'),
    (Component: TLfsRaceMap; Units: 'LfsTypes,LfsCanvas'),
    (Component: TLfsRace3D; Units: 'LfsRace'),
    (Component: TLfsUITreeView; Units: 'LfsUIProject'),
    (Component: TLfsUIProjectGroup; Units: 'LfsTypes'),
    (Component: TLfsUIProjectRunner; Units: 'LfsTypes,LfsUI,LfsUIProject,LfsUISessions'),
    (Component: TLfsUIProjectTester; Units: 'LfsTypes'),
    (Component: TLfsGameRecorder; Units: 'LfsTypes'));

procedure TLfsEventEditor.RequiresUnits(Proc: TGetStrProc);
var
  Units: TStringList;
  i, j, k: Integer;
begin
  Units := TStringList.Create;
  try
    for i := 0 to Designer.Root.ComponentCount - 1 do
      for j := 0 to High(EventUnits) do
        if Designer.Root.Components[i] is EventUnits[j].Component then
          begin
            Units.CommaText := EventUnits[j].Units;
            for k := 0 to Units.Count - 1 do
              Proc(Units[k]);
          end;
  finally
    Units.Free;
  end;
end;

procedure TLfsUIProjectEditor.Edit;
begin
  if Component is TLfsUIProject then
    ShowCollectionEditor(Designer, Component, TLfsUIProject(Component).Screens, 'Screens')
  else
    ShowCollectionEditor(Designer, Component, (Component as TLfsUIProjectGroup).Projects, 'Projects');
end;

procedure TLfsUIProjectEditor.ExecuteVerb(Index: Integer);
begin
  Edit;
end;

function TLfsUIProjectEditor.GetVerb(Index: Integer): string;
begin
  if Component is TLfsUIProject then Result := 'Screens...' else Result := 'Projects...';
end;

function TLfsUIProjectEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

// The first two are TLfsSplit's
procedure TLfsSplitPanelEditor.ExecuteVerb(Index: Integer);
var
  Pane, Next: TLfsSplitPanel;
  i: Integer;
begin
  Pane := Component as TLfsSplitPanel;
  if Index > Ord(High(TLfsSplit)) then
    begin
      Designer.SelectComponent(Pane.Splitter);
      Pane.RemovePane;
    end
  else
    begin
      Next := Pane.SplitPane(TLfsSplit(Index));
      for i := 0 to Next.Owner.ComponentCount - 1 do
        if (Next.Owner.Components[i] is TLfsSplitPanel) and (Next.Owner.Components[i].Name = '') then
          Next.Owner.Components[i].Name := Designer.UniqueName(TLfsSplitPanel.ClassName);
      Designer.SelectComponent(Next);
    end;
  Designer.Modified;
end;

function TLfsSplitPanelEditor.GetVerb(Index: Integer): string;
begin
  case Index of
    0: Result := 'Split Vertically';
    1: Result := 'Split Horizontally';
  else
    Result := 'Delete Pane';
  end;
end;

// A panel that is split has none: its panes have
function TLfsSplitPanelEditor.GetVerbCount: Integer;
var
  Pane: TLfsSplitPanel;
begin
  Pane := Component as TLfsSplitPanel;
  if Pane.Panes <> nil then Result := 0
  else if Pane.Splitter = nil then Result := 2
  else Result := 3;
end;

// What a game has as an InSim program is nothing for a recording
procedure HidePlayerSettings;
const
  Names: array[0..9] of string = ('Flags', 'Host', 'ButtonIDs', 'Prefix', 'Version', 'UpdateRate', 'OnConnect',
    'OnDisconnect', 'OnConsole', 'OnError');
var
  i: Integer;
begin
  for i := 0 to High(Names) do
    UnlistPublishedProperty(TLfsGamePlayer, Names[i]);
end;

procedure Register;
var
  i: Integer;
begin
  HidePlayerSettings;
  RegisterComponents('LiveForSpeed', [TLfsGame, TLfsUI, TLfsRace, TLfsRaceMap, TLfsRadar,
    TLfsRace3D, TLfsUIDesigner, TLfsUIInspector, TLfsUITreeView, TLfsUIProject, TLfsUIProjectGroup,
    TLfsUIProjectRunner, TLfsUIScriptEdit, TLfsDatabase, TLfsGameEmulator, TLfsUIProjectTester, TLfsGameRecorder,
    TLfsGamePlayer, TLfsTimeline, TLfsMomentList, TLfsScreenView, TLfsLogView, TLfsSplitPanel]);
  for i := 0 to High(EventUnits) do
    RegisterSelectionEditor(EventUnits[i].Component, TLfsEventEditor);
  RegisterComponentEditor(TLfsUIProject, TLfsUIProjectEditor);
  RegisterComponentEditor(TLfsUIProjectGroup, TLfsUIProjectEditor);
  RegisterComponentEditor(TLfsSplitPanel, TLfsSplitPanelEditor);
end;

end.

