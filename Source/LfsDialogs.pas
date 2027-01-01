{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsDialogs;

{$INCLUDE .\LfsDefines.inc}

// Dialogs made in code by the components (no form files): the form, its controls placed in
// pixels, and the OK / Cancel buttons at its bottom right; the folder file dialogs open
// in, and a list sorted by a click on a heading.

interface

uses
  Windows, Controls, Forms, StdCtrls, ComCtrls, Dialogs;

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
// Dialog's Execute, in the middle of the window it is opened from
function LfsExecute(Dialog: TCommonDialog): boolean;
// Between LfsCenterDialog(true) and (false) the first of Windows' dialogs opens there: for one that is no component
procedure LfsCenterDialog(Centered: boolean);
// The window a dialog belongs to: the active form's, a form inside it aside, else the main form's, else the application's
function LfsActiveWindow: HWND;
// Wnd in the middle of the window Over, on its monitor as a whole; it stays where it is when Over is not to be seen
procedure LfsCenterWindow(Wnd, Over: HWND);
// The sort arrow on the header of Column (ascending: up), none on the other columns
procedure ShowSortArrow(ListView: TListView; Column: Integer; Ascending: boolean);
// A click on the header of Column: the same column again reverses the order, another one
// sorts ascending; the arrow follows and the list sorts (its OnCompare)
procedure SortByColumn(ListView: TListView; Column: Integer; var SortColumn: Integer; var Ascending: boolean);

implementation

uses
  Messages, SysUtils, CommCtrl, Math;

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
  {$IF Declared(TTaskDialogConfig)}
  Dialog.FileName := IncludeTrailingPathDelimiter(Dialog.InitialDir) + Name;
  {$ELSE}
  // Delphi 7's own VCL opens the older dialog: with a folder alone it is not shown, without an error, and with one before
  // the name it opens in Documents
  Dialog.FileName := Name;
  {$IFEND}
end;

function LfsActiveWindow: HWND;
begin
  if Assigned(Screen.ActiveCustomForm) then Result := GetParentForm(Screen.ActiveCustomForm).Handle
  else if Assigned(Application.MainForm) and Application.MainForm.Visible then Result := Application.MainForm.Handle
  else Result := Application.Handle;
end;

procedure LfsCenterWindow(Wnd, Over: HWND);
var
  R, Place, Area: TRect;
  X, Y: Integer;
begin
  if not IsWindowVisible(Over) or IsIconic(Over) then exit;
  GetWindowRect(Wnd, R);
  GetWindowRect(Over, Place);
  Area := Screen.MonitorFromRect(Place).WorkareaRect;
  X := Min((Place.Left + Place.Right - R.Right + R.Left) div 2, Area.Right - R.Right + R.Left);
  Y := Min((Place.Top + Place.Bottom - R.Bottom + R.Top) div 2, Area.Bottom - R.Bottom + R.Top);
  SetWindowPos(Wnd, 0, Max(X, Area.Left), Max(Y, Area.Top), 0, 0, SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
end;

var
  CenterHook: HHOOK; // while LfsCenterDialog is on
  CenterOver: HWND; // the window the next dialog goes over, 0 once it is there

// A dialog is about to be shown: only now it has its last size and place, whichever of Windows' it is, and nothing of it
// is painted
function CenterProc(Code: Integer; Sent: WPARAM; Data: LPARAM): LRESULT; stdcall;
var
  Call: PCWPRetStruct;
  Name: array[0..15] of Char;
begin
  Call := PCWPRetStruct(Data);
  if (Code >= 0) and (CenterOver <> 0) and (Call^.message = WM_SHOWWINDOW) and (Call^.wParam <> 0) and
    (GetWindowLong(Call^.hwnd, GWL_STYLE) and WS_CHILD = 0) and
    (GetClassName(Call^.hwnd, Name, Length(Name)) > 0) and (string(Name) = '#32770') then
    begin
      LfsCenterWindow(Call^.hwnd, CenterOver);
      CenterOver := 0;
    end;
  Result := CallNextHookEx(CenterHook, Code, Sent, Data);
end;

procedure LfsCenterDialog(Centered: boolean);
begin
  if CenterHook <> 0 then UnhookWindowsHookEx(CenterHook);
  CenterHook := 0;
  if not Centered then exit;
  CenterOver := LfsActiveWindow;
  CenterHook := SetWindowsHookEx(WH_CALLWNDPROCRET, @CenterProc, 0, GetCurrentThreadId);
end;

function LfsExecute(Dialog: TCommonDialog): boolean;
begin
  LfsCenterDialog(true);
  try
    Result := Dialog.Execute;
  finally
    LfsCenterDialog(false);
  end;
end;

procedure ShowSortArrow(ListView: TListView; Column: Integer; Ascending: boolean);
const
  HDF_SORTUP = $0400;
  HDF_SORTDOWN = $0200;
var
  Header: HWND;
  Item: THDItem;
  i: Integer;
begin
  Header := ListView_GetHeader(ListView.Handle);
  for i := 0 to ListView.Columns.Count - 1 do
    begin
      ZeroMemory(@Item, SizeOf(Item));
      Item.Mask := HDI_FORMAT;
      Header_GetItem(Header, i, Item);
      Item.Fmt := Item.Fmt and not (HDF_SORTUP or HDF_SORTDOWN);
      if i = Column then
        if Ascending then
          Item.Fmt := Item.Fmt or HDF_SORTUP
        else
          Item.Fmt := Item.Fmt or HDF_SORTDOWN;
      Header_SetItem(Header, i, Item);
    end;
end;

procedure SortByColumn(ListView: TListView; Column: Integer; var SortColumn: Integer; var Ascending: boolean);
begin
  if Column = SortColumn then
    Ascending := not Ascending
  else
    Ascending := true;
  SortColumn := Column;
  ShowSortArrow(ListView, SortColumn, Ascending);
  ListView.AlphaSort;
end;

end.
