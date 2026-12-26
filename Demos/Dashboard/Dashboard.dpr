program Dashboard;

uses
  Forms,
  Dashboard_frmMain in 'Dashboard_frmMain.pas' {frmMain},
  Dashboard_frmGauges in 'Dashboard_frmGauges.pas' {frmGauges},
  DemoCommon in '..\DemoCommon.pas';

{$R *.res}

begin
  Application.Initialize;
  Application.Title := 'LfsInSim [Dashboard]';
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.

