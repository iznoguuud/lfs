unit LfsUIStudio_frmAbout;

// The About dialog of LfsUI Studio and LfsUI Runner: each program creates it at its start (its .dpr)

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ExtCtrls, jpeg; // jpeg: the class of the logo in the form file

type
  TfrmAbout = class(TForm)
    imgLogo: TImage;
    lblProgram: TLabel;
    lblVersion: TLabel;
    lblDescription: TLabel;
    bvlLegal: TBevel;
    lblCopyright: TLabel;
    lblLicense: TLabel;
    lblCredits: TLabel;
    lblLink: TLabel;
    btnClose: TButton;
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
  LfsUIStudio_Common;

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
  OpenLink(TLabel(Sender).Caption);
  Close;
end;

end.
