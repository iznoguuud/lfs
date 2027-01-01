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

unit LfsUIRunner_frmOptions;

// Tools > Options of LfsUI Runner: the folder of the recordings, which its console and LfsUI Player use too (lfsui.ini).
// OK applies it.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls, ComCtrls;

type
  TfrmOptions = class(TForm)
    pgcOptions: TPageControl;
    tsRecordings: TTabSheet;
    lblRecordings: TLabel;
    edtRecordings: TEdit;
    btnRecordings: TButton;
    lblRecordingsNote: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
    procedure btnRecordingsClick(Sender: TObject);
  private
    procedure Load;
    procedure Apply;
  end;

// The options edited and, after OK, applied
procedure EditOptions;

implementation

uses
  LfsUI_Common, LfsUIRecording, LfsUIRelease, LfsUIRunner_dmMain;

{$R *.dfm}

procedure EditOptions;
begin
  with TfrmOptions.Create(Application) do
    try
      Load;
      if ShowModal = mrOk then Apply;
    finally
      Free;
    end;
end;

// The dialog begins in the folder of the field, the one beside the program when that is empty
procedure TfrmOptions.btnRecordingsClick(Sender: TObject);
var
  Folder: string;
begin
  Folder := LfsUIRecordingsIn(Trim(edtRecordings.Text));
  if ChooseFolder('Recordings folder', Folder) then edtRecordings.Text := Folder;
end;

procedure TfrmOptions.Load;
begin
  edtRecordings.Text := RecordingsFolder;
end;

procedure TfrmOptions.Apply;
begin
  dmMain.RecordIn(Trim(edtRecordings.Text));
end;

end.
