program RaceMaps;

uses
  Forms,
  DemoCommon in '..\DemoCommon.pas',
  RaceMaps_frmMain in 'RaceMaps_frmMain.pas' {frmMain};

{$R *.res}

begin
  Application.Initialize;
  Application.Title := 'LfsInSim [RaceMap]';
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
