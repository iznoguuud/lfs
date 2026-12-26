program LfsUIRunner;

uses
  Forms,
  LfsUIRunner_frmMain in 'LfsUIRunner_frmMain.pas' {Form1},
  LfsUIRunner_dmMain in 'LfsUIRunner_dmMain.pas' {dmMain: TDataModule},
  LfsUIStudio_Settings in 'LfsUIStudio_Settings.pas',
  LfsUIStudio_frmAbout in 'LfsUIStudio_frmAbout.pas' {frmAbout};

{$R *.res}
// The product version LfsUI Runner and LfsUI Studio share (LfsUIVersion.rc, built by build.ps1)
{$R LfsUIRunnerVersion.res}

begin
  Application.Initialize;
  Application.Title := 'LfsUI Runner';
  // The data module first: the form's race map links its race
  Application.CreateForm(TdmMain, dmMain);
  Application.CreateForm(TForm1, Form1);
  Application.CreateForm(TfrmAbout, frmAbout);
  Application.Run;
end.