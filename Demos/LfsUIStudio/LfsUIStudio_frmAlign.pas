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

unit LfsUIStudio_frmAlign;

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ExtCtrls, LfsUILayout;

type
  // The radio items are the values of TLfsUIAlignment, in their order
  TfrmAlign = class(TForm)
    grpHorizontal: TRadioGroup;
    grpVertical: TRadioGroup;
    btnOK: TButton;
    btnCancel: TButton;
  public
    // Aligns the selection with the options chosen (an undo step)
    procedure Execute(Document: TLfsUILayout);
  end;

implementation

{$R *.dfm}

procedure TfrmAlign.Execute(Document: TLfsUILayout);
begin
  Document.AlignSelection(TLfsUIAlignment(grpHorizontal.ItemIndex),
    TLfsUIAlignment(grpVertical.ItemIndex));
end;

end.