program Race3D;

uses
  Forms,
  Race3D_frmMain in 'Race3D_frmMain.pas' {frmMain};

{$R *.res}

begin
  Application.Initialize;
  Application.Title := 'LfsInSim [Race3D]';
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
