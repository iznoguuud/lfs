{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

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
