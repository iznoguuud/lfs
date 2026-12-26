unit LfsDialogs;

{$INCLUDE .\LfsDefines.inc}

// Dialogs made in code by the components (no form files): the form, its controls placed in
// pixels, and the OK / Cancel buttons at its bottom right; and the folder file dialogs open in.

interface

uses
  Classes, Controls, Forms, StdCtrls, Dialogs;

// A dialog of FormClass owned by the application, Width x Height inside, in the middle of the
// main form, in the font of the programs' forms
function LfsNewDialog(FormClass: TFormClass; const Caption: string; Width, Height: Integer): TForm;
// A control of ControlClass on Parent (which owns it) at Left, Top, Width x Height pixels
function LfsAddControl(Parent: TWinControl; ControlClass: TControlClass;
  Left, Top, Width, Height: Integer): TControl;
// The OK button (OkText: its caption; Enter) and Cancel (Esc) at the bottom right of the dialog
procedure LfsAddDialogButtons(Form: TForm; const OkText: string);
// One line of text in a dialog titled Caption (no prompt: the title says what), Value its text first; true and Value
// the text typed when OK
function LfsInputText(const Caption: string; var Value: string): boolean;
// Dialog opens in DocumentFile's folder (the open document), or the program's without one, with Name
// (no folder) in its file name box. The folder goes into the file name too: Windows opens a dialog with
// no folder in the last one used or Documents (the current folder only when it holds files of the
// filter), and ignores InitialDir when it is the one the program passed first.
procedure LfsDialogFolder(Dialog: TOpenDialog; const DocumentFile: string; const Name: string = '');

implementation

uses
  SysUtils;

const
  ButtonWidth = 75;
  ButtonHeight = 25;
  ButtonGap = 6; // between the buttons
  ButtonMargin = 8; // from the right and bottom edges

function LfsNewDialog(FormClass: TFormClass; const Caption: string; Width, Height: Integer): TForm;
begin
  Result := FormClass.CreateNew(Application);
  Result.Caption := Caption;
  Result.BorderStyle := bsDialog;
  Result.Position := poMainFormCenter;
  Result.Font.Name := 'Tahoma';
  Result.Font.Height := -11;
  Result.ClientWidth := Width;
  Result.ClientHeight := Height;
end;

function LfsAddControl(Parent: TWinControl; ControlClass: TControlClass;
  Left, Top, Width, Height: Integer): TControl;
begin
  Result := ControlClass.Create(Parent);
  Result.Parent := Parent;
  Result.SetBounds(Left, Top, Width, Height);
end;

procedure LfsAddDialogButtons(Form: TForm; const OkText: string);

  // Place 0: the rightmost
  function AddButton(Place: Integer; const Text: string; Modal: TModalResult): TButton;
  begin
    Result := TButton(LfsAddControl(Form, TButton,
      Form.ClientWidth - ButtonMargin - ButtonWidth - Place * (ButtonWidth + ButtonGap),
      Form.ClientHeight - ButtonMargin - ButtonHeight, ButtonWidth, ButtonHeight));
    Result.Caption := Text;
    Result.ModalResult := Modal;
    Result.Anchors := [akRight, akBottom];
  end;

begin
  AddButton(1, OkText, mrOk).Default := true;
  AddButton(0, 'Cancel', mrCancel).Cancel := true;
end;

function LfsInputText(const Caption: string; var Value: string): boolean;
const
  DialogWidth = 360;
  EditHeight = 21;
var
  Form: TForm;
  Edit: TEdit;
begin
  Form := LfsNewDialog(TForm, Caption, DialogWidth, 3 * ButtonMargin + EditHeight + ButtonHeight);
  try
    Edit := TEdit(LfsAddControl(Form, TEdit, ButtonMargin, ButtonMargin, DialogWidth - 2 * ButtonMargin, EditHeight));
    Edit.Text := Value;
    LfsAddDialogButtons(Form, 'OK');
    Form.ActiveControl := Edit;
    Result := Form.ShowModal = mrOk;
    if Result then Value := Edit.Text;
  finally
    Form.Free;
  end;
end;

procedure LfsDialogFolder(Dialog: TOpenDialog; const DocumentFile: string; const Name: string = '');
begin
  if DocumentFile <> '' then
    Dialog.InitialDir := ExtractFileDir(ExpandFileName(DocumentFile))
  else
    Dialog.InitialDir := ExtractFileDir(ParamStr(0));
  Dialog.FileName := IncludeTrailingPathDelimiter(Dialog.InitialDir) + Name;
end;

end.
