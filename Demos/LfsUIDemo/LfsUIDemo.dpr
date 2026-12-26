program LfsUIDemo;

uses
  Forms,
  LfsUIDemo_frmMain in 'LfsUIDemo_frmMain.pas' {Form1};

{$R *.res}

begin
  Application.Initialize;
  Application.CreateForm(TForm1, Form1);
  Application.Run;
end.
