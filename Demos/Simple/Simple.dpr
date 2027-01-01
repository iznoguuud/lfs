{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

program Simple;

uses
	Forms,
  Simple_frmMain in 'Simple_frmMain.pas' {frmMain};

{$R *.res}

begin
  Application.Initialize;
  Application.Title := 'LfsInSim [Simple]';
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
