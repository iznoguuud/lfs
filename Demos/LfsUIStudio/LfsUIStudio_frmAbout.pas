unit LfsUIStudio_frmAbout;

// The About dialog of LfsUI Studio and LfsUI Runner: each program creates it at its start (its .dpr)

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ShellApi, ExtCtrls, jpeg; // jpeg: the class of the logo in the form file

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

// A value of the version info of a file (ProductName, FileVersion ...), in its first language;
// '' when it has none
function VersionValue(const FileName, Name: string): string;
type
  TTranslation = packed record
    Language, CodePage: Word;
  end;
var
  Size, Handle, Length: DWORD;
  Info: Pointer;
  Translation: ^TTranslation;
  Value: PChar;
begin
  Result := '';
  Size := GetFileVersionInfoSize(PChar(FileName), Handle);
  if Size = 0 then exit;
  GetMem(Info, Size);
  try
    if not GetFileVersionInfo(PChar(FileName), 0, Size, Info) or
      not VerQueryValue(Info, '\VarFileInfo\Translation', Pointer(Translation), Length) or
      (Length < SizeOf(TTranslation)) then exit;
    if VerQueryValue(Info, PChar(Format('\StringFileInfo\%.4x%.4x\%s',
      [Translation.Language, Translation.CodePage, Name])), Pointer(Value), Length) then
      Result := Trim(Value);
  finally
    FreeMem(Info);
  end;
end;

// The places {program}, {version} and {copyright} in the captions of the form and its labels filled: the name of the
// program that shows it, its version info's version and copyright
procedure TfrmAbout.FormCreate(Sender: TObject);

  function Filled(const Text: string): string;
  begin
    Result := StringReplace(Text, '{program}', ProgramName, []);
    Result := StringReplace(Result, '{version}', VersionValue(ParamStr(0), 'FileVersion'), []);
    Result := Trim(StringReplace(Result, '{copyright}', VersionValue(ParamStr(0), 'LegalCopyright'), []));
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
  ShellExecute(0, 'open', PChar(TLabel(Sender).Caption), nil, nil, SW_SHOWNORMAL);
  Close;
end;

end.
