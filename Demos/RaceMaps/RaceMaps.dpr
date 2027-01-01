{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

program RaceMaps;

uses
  Forms,
  DemoCommon in '..\DemoCommon.pas',
  RaceMaps_frmMain in 'RaceMaps_frmMain.pas' {frmMain};

{$R *.res}

begin
  Application.Initialize;
  Application.Title := 'LfsInSim [RaceMap]';
  Application.CreateForm(TfrmMain, frmMain);
  Application.Run;
end.
