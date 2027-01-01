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

unit LfsUIStudio_frmAbout;

// The About dialog of LfsUI Studio and LfsUI Runner: each program creates it at its start (its .dpr)

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ExtCtrls;

type
  TfrmAbout = class(TForm)
    lblVersion: TLabel;
    lblDescription: TLabel;
    bvlLegal: TBevel;
    lblCopyright: TLabel;
    lblLicense: TLabel;
    lblCredits: TLabel;
    btnClose: TButton;
    Button1: TButton;
    Button2: TButton;
    procedure FormCreate(Sender: TObject);
    procedure lblLinkClick(Sender: TObject);
  private
    { Private declarations }
  public
    { Public declarations }
  end;

var
  frmAbout: TfrmAbout;

implementation

uses
  LfsUIRelease, LfsUI_Common;

{$R *.dfm}

// The places {program}, {version} and {copyright} in the captions of the form and its labels filled: the name of the
// program that shows it, its version info's version and copyright
procedure TfrmAbout.FormCreate(Sender: TObject);

  function Filled(const Text: string): string;
  begin
    Result := StringReplace(Text, '{program}', ProgramName, []);
    Result := StringReplace(Result, '{version}', VersionValue('FileVersion'), []);
    Result := Trim(StringReplace(Result, '{copyright}', VersionValue('LegalCopyright'), []));
  end;

var
  i: Integer;
begin
  Caption := Filled(Caption);
  for i := 0 to ComponentCount - 1 do
    if Components[i] is TLabel then
      TLabel(Components[i]).Caption := Filled(TLabel(Components[i]).Caption);
end;

procedure TfrmAbout.lblLinkClick(Sender: TObject);
begin
  OpenLink('https://'+TLabel(Sender).Caption);
  Close;
end;

end.
