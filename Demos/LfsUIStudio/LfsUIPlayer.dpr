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

program LfsUIPlayer;

uses
  Forms,
  ThemeUi in 'ThemeUi.pas',
  LfsUIPlayer_frmMain in 'LfsUIPlayer_frmMain.pas' {frmPlayer},
  LfsUIPlayer_frmOptions in 'LfsUIPlayer_frmOptions.pas' {frmOptions},
  LfsUIStudio_frmAbout in 'LfsUIStudio_frmAbout.pas' {frmAbout};

{$R *.res}
// The product version the programs share (LfsUIVersion.rc, built by build.ps1)
{$R LfsUIPlayerVersion.res}

begin
  Application.Initialize;
  Application.Title := 'LfsUI Player';
  Application.CreateForm(TfrmPlayer, frmPlayer);
  Application.CreateForm(TfrmAbout, frmAbout);
  Application.Run;
end.
