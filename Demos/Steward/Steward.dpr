program Steward;

uses
  Forms,
  Steward_frmMain in 'Steward_frmMain.pas' {frmMain},
  Steward_Model in 'Steward_Model.pas',
  DemoCommon in '..\DemoCommon.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.Title := 'LfsInSim [Steward]';
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
