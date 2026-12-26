unit LfsRegister;

interface

uses
  Classes, DesignIntf, DesignEditors;

type
  TLfsInSimEditor = class(TSelectionEditor)
  public
    procedure RequiresUnits(Proc: TGetStrProc); override;
  end;

  TLfsRaceMapEditor = class(TSelectionEditor)
  public
    procedure RequiresUnits(Proc: TGetStrProc); override;
  end;

  // A double click on a TLfsUIProject opens the list of its screens (the collection editor)
  TLfsUIProjectEditor = class(TComponentEditor)
  public
    procedure Edit; override;
    procedure ExecuteVerb(Index: Integer); override;
    function GetVerb(Index: Integer): string; override;
    function GetVerbCount: Integer; override;
  end;

procedure Register;

implementation

uses
  ColnEdit,
  InSim, LfsSocket, LfsTypes, LfsInSim, LfsOutSim, LfsOutGauge, LfsRace, LfsRaceMap, LfsCanvas, LfsUI, LfsRadar,
  LfsRace3D, LfsUILayout, LfsUIDesigner, LfsUIInspector, LfsUITreeView, LfsUIProject, LfsUIProjectRunner,
  LfsUIMultiProjectRunner, LfsUIScriptEdit, LfsSqlite, LfsEmulator, LfsUIProjectTest;

procedure TLfsInSimEditor.RequiresUnits(Proc: TGetStrProc);
begin
  Proc('InSim');
end;

procedure TLfsRaceMapEditor.RequiresUnits(Proc: TGetStrProc);
begin
  Proc('LfsTypes');
  Proc('LfsCanvas');
end;

procedure TLfsUIProjectEditor.Edit;
begin
  ShowCollectionEditor(Designer, Component, (Component as TLfsUIProject).Screens, 'Screens');
end;

procedure TLfsUIProjectEditor.ExecuteVerb(Index: Integer);
begin
  Edit;
end;

function TLfsUIProjectEditor.GetVerb(Index: Integer): string;
begin
  Result := 'Screens...';
end;

function TLfsUIProjectEditor.GetVerbCount: Integer;
begin
  Result := 1;
end;

procedure Register;
begin
  RegisterComponents('LiveForSpeed', [TLfsInSim, TLfsUI, TLfsOutSim, TLfsOutGauge, TLfsRace, TLfsRaceMap, TLfsRadar,
    TLfsRace3D, TLfsUIDesigner, TLfsUIInspector, TLfsUITreeView, TLfsUIProject, TLfsUIProjectRunner,
    TLfsUIMultiProjectRunner, TLfsUIScriptEdit, TLfsDatabase, TLfsEmulator, TLfsUIProjectTest]);
  RegisterSelectionEditor(TLfsInSim, TLfsInSimEditor);
  RegisterSelectionEditor(TLfsRaceMap, TLfsRaceMapEditor);
  RegisterComponentEditor(TLfsUIProject, TLfsUIProjectEditor);
end;

end.

