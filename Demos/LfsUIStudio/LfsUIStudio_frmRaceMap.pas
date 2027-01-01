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

unit LfsUIStudio_frmRaceMap;

// The race in LFS on a map while the project runs there (Run in LFS): the track and the cars of
// the studio's race (TLfsRace on the run's game, the one the script asks about), in a window
// beside the studio's as the script's is (View > Race map). A click on a car views it in LFS, a
// double click fits the track to the window, the wheel zooms; a car's hint names its driver.
// Its bounds and whether it is open are kept in the studio's settings; it shows only with a project
// (TfrmSide).

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, StdCtrls, LfsRace,
  LfsRaceMap, LfsUIStudio_frmMain;

type
  TfrmRaceMap = class(TfrmSide)
    LfsRaceMap1: TLfsRaceMap;
    procedure FormDestroy(Sender: TObject);
  public
    // The race it shows
    procedure Attach(Race: TLfsRace);
    // Running in LFS or not: the map's title says when it is not
    procedure RunChanged(Running: boolean);
  end;

var
  frmRaceMap: TfrmRaceMap;

implementation

{$R *.dfm}

// Destroyed before the main form, whose run still changes as it goes (disconnecting)
procedure TfrmRaceMap.FormDestroy(Sender: TObject);
begin
  frmRaceMap := nil;
end;

procedure TfrmRaceMap.Attach(Race: TLfsRace);
begin
  LfsRaceMap1.Race := Race;
  RunChanged(false);
end;

procedure TfrmRaceMap.RunChanged(Running: boolean);
begin
  if Running then
    LfsRaceMap1.Caption := ''
  else
    LfsRaceMap1.Caption := 'Not running in LFS';
end;

end.
