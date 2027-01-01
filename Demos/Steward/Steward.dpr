{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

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
