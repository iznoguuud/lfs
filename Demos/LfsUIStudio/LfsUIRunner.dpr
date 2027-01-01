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

program LfsUIRunner;

uses
  Forms,
  ThemeUi in 'ThemeUi.pas',
  LfsUIRunner_frmMain in 'LfsUIRunner_frmMain.pas' {frmMain},
  LfsUIRunner_dmMain in 'LfsUIRunner_dmMain.pas' {dmMain: TDataModule},
  LfsUIRunner_frmOptions in 'LfsUIRunner_frmOptions.pas' {frmOptions},
  LfsUIRunner_frmLapper in 'LfsUIRunner_frmLapper.pas' {frmLapper},
  LfsUIStudio_Settings in 'LfsUIStudio_Settings.pas',
  LfsUIStudio_frmHub in 'LfsUIStudio_frmHub.pas' {frmHub},
  LfsUIStudio_frmInsimEdit in 'LfsUIStudio_frmInsimEdit.pas' {frmInsimEdit},
  LfsUIStudio_frmAbout in 'LfsUIStudio_frmAbout.pas' {frmAbout};

{$R *.res}
// The product version LfsUI Runner and LfsUI Studio share (LfsUIVersion.rc, built by build.ps1)
{$R LfsUIRunnerVersion.res}

begin
  Application.Initialize;
  Application.Title := 'LfsUI Runner';
  // The data module first: the form's race map links its race
  Application.CreateForm(TdmMain, dmMain);
  Application.CreateForm(TfrmMain, frmMain);
  Application.CreateForm(TfrmAbout, frmAbout);
  Application.Run;
end.