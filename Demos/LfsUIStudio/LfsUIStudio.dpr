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

program LfsUIStudio;

uses
  Forms,
  LfsUIScriptEdit,
  ThemeUi in 'ThemeUi.pas',
  LfsUIStudio_Tools in 'LfsUIStudio_Tools.pas',
  LfsUIStudio_frmMain in 'LfsUIStudio_frmMain.pas' {frmMain},
  LfsUIStudio_frmAbout in 'LfsUIStudio_frmAbout.pas' {frmAbout},
  LfsUIStudio_frmAlign in 'LfsUIStudio_frmAlign.pas' {frmAlign},
  LfsUIStudio_frmValues in 'LfsUIStudio_frmValues.pas' {frmValues},
  LfsUIStudio_Settings in 'LfsUIStudio_Settings.pas',
  LfsUIStudio_frmHub in 'LfsUIStudio_frmHub.pas' {frmHub},
  LfsUIStudio_frmInsimEdit in 'LfsUIStudio_frmInsimEdit.pas' {frmInsimEdit},
  LfsUIStudio_frmOptions in 'LfsUIStudio_frmOptions.pas' {frmOptions},
  LfsUIStudio_frmDesigner in 'LfsUIStudio_frmDesigner.pas' {frmDesigner},
  LfsUIStudio_frmRaceMap in 'LfsUIStudio_frmRaceMap.pas' {frmRaceMap},
  LfsUIStudio_frmFind in 'LfsUIStudio_frmFind.pas' {frmFind};

{$R *.RES}
// The product version LfsUI Studio and LfsUI Runner share (LfsUIVersion.rc)
{$R LfsUIStudioVersion.res}

begin
  // Started by an AI assistant, for the tools of the studio that runs: no window
  if ToolsBridge then exit;

	// theme of the windows and of the message dialogs
	// ThemeUi_SetCaptions(false);

  // the script editor takes the colours of a theme itself (WM_SYSCOLORCHANGE)
  ThemeUi_Exclude([TLfsUIScriptEdit]);

  Application.Initialize;
  Application.Title := 'LfsUI Studio';
  Application.CreateForm(TfrmMain, frmMain);
  Application.CreateForm(TfrmDesigner, frmDesigner);
  Application.CreateForm(TfrmRaceMap, frmRaceMap);
  Application.CreateForm(TfrmFind, frmFind);
  Application.CreateForm(TfrmAbout, frmAbout);
  Application.Run;
end.
