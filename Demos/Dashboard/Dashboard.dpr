{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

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

