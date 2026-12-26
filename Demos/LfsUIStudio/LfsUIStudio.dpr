program LfsUIStudio;

uses
  Forms,
  LfsUIStudio_Tools in 'LfsUIStudio_Tools.pas',
  LfsUIStudio_frmMain in 'LfsUIStudio_frmMain.pas' {frmMain},
  LfsUIStudio_frmAbout in 'LfsUIStudio_frmAbout.pas' {frmAbout},
  LfsUIStudio_frmAlign in 'LfsUIStudio_frmAlign.pas' {frmAlign},
  LfsUIStudio_frmValues in 'LfsUIStudio_frmValues.pas' {frmValues},
  LfsUIStudio_Settings in 'LfsUIStudio_Settings.pas',
  LfsUIStudio_frmOptions in 'LfsUIStudio_frmOptions.pas' {frmOptions},
  LfsUIStudio_frmDesigner in 'LfsUIStudio_frmDesigner.pas' {frmDesigner},
  LfsUIStudio_frmRaceMap in 'LfsUIStudio_frmRaceMap.pas' {frmRaceMap};

{$R *.RES}
// The product version LfsUI Studio and LfsUI Runner share (LfsUIVersion.rc)
{$R LfsUIStudioVersion.res}

begin
  // Started by an AI assistant, for the tools of the studio that runs: no window
  if ToolsBridge then exit;
  Application.Initialize;
  Application.Title := 'LfsUI Studio';
  Application.CreateForm(TfrmMain, frmMain);
  Application.CreateForm(TfrmDesigner, frmDesigner);
  Application.CreateForm(TfrmRaceMap, frmRaceMap);
  Application.CreateForm(TfrmAbout, frmAbout);
  Application.Run;
end.
