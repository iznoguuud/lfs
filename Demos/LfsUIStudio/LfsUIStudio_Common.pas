unit LfsUIStudio_Common;

// What LfsUI Studio's forms and LfsUI Runner's window share: the program's name and the caption naming the document,
// message boxes over the active window, logs in list boxes with their errors red, the help file beside the program.

interface

uses
  Windows, SysUtils, Classes, Graphics, Controls, Forms, {$IFDEF UNICODE} UITypes, {$ENDIF} Dialogs, StdCtrls, ExtCtrls,
  Menus, ActnList, ComCtrls, Math, LfsTypes;

// The folder a new project is offered, with its delimiter: LfsProjectsFolder, or, where the user cannot write there
// (Program Files), a folder of Documents, made when it is not there
function NewProjectFolder: string;

// The program's name: Application.Title as the .dpr sets it, taken the first time it is asked for (afterwards the
// title follows the caption, which names the document)
function ProgramName: string;

// A value of the program's version info (ProductName, FileVersion ...), in its first language; '' when it has none
function VersionValue(const Name: string): string;

// An address, or a file, opened with what Windows has for it
procedure OpenLink(const Address: string);

// Form's caption 'Document - Program' ('Program' without a document), the application's title with it: a Delphi 7
// program's taskbar button is the application's window (with MainFormOnTaskbar it is the form's)
procedure SetProgramCaption(Form: TForm; const Document: string);

// A name as the caption of a menu item or an action: an & in it is shown, no key
function MenuText(const Name: string): string;

// The help file beside the program, Help.chm (one for all the programs), opened in Windows' HTML Help at the page
// made of the document Name (LfsJsApi: LfsJsApi.md), without one at the program's own; at its Section, a heading as a
// link in the document names it (ai-assistant)
procedure OpenHelp(Name: string = ''; const Section: string = '');

// Every action of List brought up to date, for a state that begins while the program is busy: by themselves they are
// only when it is idle
procedure RefreshActions(List: TActionList);

// List made a log's: its lines drawn in its font, an error's red, a passed test's total green (AddLogLine); the line
// under the mouse selected for its popup menu
procedure MakeLogList(List: TListBox);
// Line put at the end of a log's list (MakeLogList), in the colour of its Kind, and scrolled to unless the list
// was scrolled away from its end; past MaxLines (0: no limit) the oldest tenth goes. Tag: a number of the caller's
procedure AddLogLine(List: TListBox; const Line: string; Kind: TLfsLogKind; MaxLines: Integer = 0; Tag: Word = 0);
// The Kind of a log's line, and its Tag
function LogLineKind(List: TListBox; Index: Integer): TLfsLogKind;
function LogLineTag(List: TListBox; Index: Integer): Word;
// The selected line on the clipboard
procedure CopyLogLine(List: TListBox);

// Row Index of List, added when it is the next one, with Cells in its columns. A text is set only when it differs: a
// list is refreshed in place
function SetRow(List: TListView; Index: Integer; const Cells: array of string): TListItem;
// The rows from Count on removed
procedure CutRows(List: TListView; Count: Integer);

// A message box centred over the active window (the main window when none is)
function Ask(const Text: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons): Integer; overload;
// ... its buttons named by Captions, in the order of TMsgDlgBtn (each as wide as its caption); Default, from 0, is the
// one Enter presses. Link: an address mbHelp opens, the box stays
function Ask(const Text: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons;
  const Captions: array of string; Default: Integer = 0; const Link: string = ''): Integer; overload;

type
  TCondition = function: boolean of object;

// A box with Text and Cancel until Condition is true; false when cancelled
function WaitUntil(const Text: string; Condition: TCondition): boolean;

// Another name for Name asked for: false when it stays as it is
function AskNewName(const Name: string; out NewName: string): boolean;
// The value Name of Values (name=value) is NewName; false, and told, when it cannot be
function RenameValue(Values: TStrings; const Name, NewName: string): boolean;

implementation

uses
  ShellAPI, ShlObj, Clipbrd, LfsDialogs;

type
  // A log's list's drawing, popup menu and scrolling (MakeLogList), owned by the list
  TLogList = class(TComponent)
  private
    FList: TListBox;
    FEndTop: Integer; // the top line when last scrolled to the end, -1 once scrolled away from it
    procedure Add(const Line: string; Kind: TLfsLogKind; MaxLines: Integer; Tag: Word);
    procedure DrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
    procedure ContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
  end;

  // Ends the dialog it is on once the condition is true (WaitUntil)
  TWaitTimer = class(TTimer)
  private
    FCondition: TCondition;
    procedure Look(Sender: TObject);
  end;

  // The click of a box's mbHelp (Ask): its Hint is the address
  TBoxLink = class
    class procedure Click(Sender: TObject);
  end;

var
  FProgramName: string;

// A file can be made in Folder, which is there
function CanWriteTo(const Folder: string): boolean;
var
  FileName: array[0..MAX_PATH] of Char;
begin
  Result := GetTempFileName(PChar(Folder), 'lfs', 0, FileName) <> 0;
  if Result then DeleteFile(FileName);
end;

function NewProjectFolder: string;
const
  OfDocuments = 'LfsUI Projects\';
var
  Documents: array[0..MAX_PATH] of Char;
begin
  Result := LfsProgramFile(LfsProjectsFolder);
  if CanWriteTo(Result) then exit;
  if SHGetSpecialFolderPath(0, Documents, CSIDL_PERSONAL, false) then
    begin
      Result := IncludeTrailingPathDelimiter(Documents) + OfDocuments;
      if ForceDirectories(Result) then exit;
    end;
  Result := ExtractFilePath(ParamStr(0));
end;

function ProgramName: string;
begin
  if FProgramName = '' then FProgramName := Application.Title;
  Result := FProgramName;
end;

function VersionValue(const Name: string): string;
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
  Size := GetFileVersionInfoSize(PChar(ParamStr(0)), Handle);
  if Size = 0 then exit;
  GetMem(Info, Size);
  try
    if not GetFileVersionInfo(PChar(ParamStr(0)), 0, Size, Info) or
      not VerQueryValue(Info, '\VarFileInfo\Translation', Pointer(Translation), Length) or
      (Length < SizeOf(TTranslation)) then exit;
    if VerQueryValue(Info, PChar(Format('\StringFileInfo\%.4x%.4x\%s',
      [Translation.Language, Translation.CodePage, Name])), Pointer(Value), Length) then
      Result := Trim(Value);
  finally
    FreeMem(Info);
  end;
end;

procedure OpenLink(const Address: string);
begin
  ShellExecute(0, 'open', PChar(Address), nil, nil, SW_SHOWNORMAL);
end;

procedure SetProgramCaption(Form: TForm; const Document: string);
begin
  if Document = '' then Form.Caption := ProgramName else Form.Caption := Document + ' - ' + ProgramName;
  Application.Title := Form.Caption;
end;

function MenuText(const Name: string): string;
begin
  Result := StringReplace(Name, '&', '&&', [rfReplaceAll]);
end;

procedure OpenHelp(Name: string = ''; const Section: string = '');
const
  HelpFile = 'Help.chm';
var
  FileName: string;
begin
  FileName := LfsProgramFile(HelpFile);
  if not FileExists(FileName) then raise Exception.CreateFmt('%s is not there', [FileName]);
  if Name = '' then Name := ChangeFileExt(ExtractFileName(Application.ExeName), '');
  Name := Name + '.htm';
  if Section <> '' then Name := Name + '#' + Section;
  if ShellExecute(Application.Handle, 'open', 'hh.exe', PChar('"' + FileName + '::/' + Name + '"'), nil,
    SW_SHOWNORMAL) <= 32 then
    raise Exception.CreateFmt('%s cannot be opened', [FileName]);
end;

procedure RefreshActions(List: TActionList);
var
  i: Integer;
begin
  for i := 0 to List.ActionCount - 1 do
    List[i].Update;
end;

// The text only: FlatLook_Ui draws the line's ground and selection.
procedure TLogList.DrawItem(Control: TWinControl; Index: Integer; Rect: TRect; State: TOwnerDrawState);
const
  Colors: array[TLfsLogKind] of TColor = (clWindowText, clRed, clGreen);
begin
  with FList.Canvas do
    begin
      Font.Color := Colors[LogLineKind(FList, Index)];
      Brush.Style := bsClear;
      TextOut(Rect.Left + 2, Rect.Top + 1, FList.Items[Index]);
    end;
end;

// A right click selects no line by itself: the one under the mouse is, none below the last. From the keyboard
// (no place) the selected one stays
procedure TLogList.ContextPopup(Sender: TObject; MousePos: TPoint; var Handled: Boolean);
begin
  if MousePos.X >= 0 then FList.ItemIndex := FList.ItemAtPos(MousePos, true);
end;

// The list follows its end while its last line is shown, or while its top line is where the last scroll to the end
// left it: a list made lower keeps its top line, which hides the last ones without anyone having scrolled
procedure TLogList.Add(const Line: string; Kind: TLfsLogKind; MaxLines: Integer; Tag: Word);
var
  Top, Dropped, i: Integer;
  Follow: boolean;
begin
  Top := FList.TopIndex;
  Follow := (Top = FEndTop) or (Top + FList.ClientHeight div FList.ItemHeight >= FList.Items.Count);
  FList.Items.AddObject(Line, TObject(MakeLong(Ord(Kind), Tag)));
  if (MaxLines > 0) and (FList.Items.Count > MaxLines) then
    begin
      // Many at once: each time the whole list is painted again
      Dropped := Max(MaxLines div 10, 1);
      FList.Items.BeginUpdate;
      try
        for i := 1 to Dropped do
          FList.Items.Delete(0);
        // The same lines stay in view
        FList.TopIndex := Max(Top - Dropped, 0);
      finally
        FList.Items.EndUpdate;
      end;
    end;
  if Follow then
    begin
      FList.TopIndex := FList.Items.Count - 1;
      FEndTop := FList.TopIndex;
    end
  else
    FEndTop := -1;
end;

const
  LogListName = 'LogList';

procedure MakeLogList(List: TListBox);
var
  Log: TLogList;
begin
  if Assigned(List.FindComponent(LogListName)) then exit; // made one already
  Log := TLogList.Create(List);
  Log.Name := LogListName;
  Log.FList := List;
  List.Style := lbOwnerDrawFixed;
  List.OnDrawItem := Log.DrawItem;
  List.OnContextPopup := Log.ContextPopup;
end;

procedure AddLogLine(List: TListBox; const Line: string; Kind: TLfsLogKind; MaxLines: Integer; Tag: Word);
begin
  (List.FindComponent(LogListName) as TLogList).Add(Line, Kind, MaxLines, Tag);
end;

// A line's object is its Kind and its Tag (TLogList.Add)
function LogLineKind(List: TListBox; Index: Integer): TLfsLogKind;
begin
  Result := TLfsLogKind(LoWord(Integer(List.Items.Objects[Index])));
end;

function LogLineTag(List: TListBox; Index: Integer): Word;
begin
  Result := HiWord(Integer(List.Items.Objects[Index]));
end;

procedure CopyLogLine(List: TListBox);
begin
  if List.ItemIndex >= 0 then Clipboard.AsText := List.Items[List.ItemIndex];
end;

function Ask(const Text: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons): Integer;
begin
  Result := Ask(Text, DlgType, Buttons, []);
end;

// Dialog shown centred over the window asking (the active one: a side window's questions over it, not the main window):
// owned by it, poOwnerFormCenter (centred as it is shown, at its final size; the main window when none is active)
function ShowOver(Dialog: TForm): Integer;
var
  Over: TCustomForm;
begin
  Over := Screen.ActiveCustomForm;
  if Assigned(Over) then
    begin
      Application.RemoveComponent(Dialog);
      Over.InsertComponent(Dialog);
    end;
  Dialog.Position := poOwnerFormCenter;
  Result := Dialog.ShowModal;
end;

procedure TWaitTimer.Look(Sender: TObject);
begin
  if FCondition then TForm(Owner).ModalResult := mrOk;
end;

function WaitUntil(const Text: string; Condition: TCondition): boolean;
var
  Dialog: TForm;
  Timer: TWaitTimer;
begin
  Dialog := CreateMessageDialog(Text, mtInformation, [mbCancel]);
  try
    Timer := TWaitTimer.Create(Dialog);
    Timer.FCondition := Condition;
    Timer.Interval := 300;
    Timer.OnTimer := Timer.Look;
    Result := ShowOver(Dialog) = mrOk;
  finally
    Dialog.Free;
  end;
end;

class procedure TBoxLink.Click(Sender: TObject);
begin
  OpenLink(TButton(Sender).Hint);
end;

function Ask(const Text: string; DlgType: TMsgDlgType; Buttons: TMsgDlgButtons;
  const Captions: array of string; Default: Integer; const Link: string): Integer;
const
  Gap = 8;
var
  Dialog: TForm;
  Shown: TList;
  Button: TButton;
  i, X, Total: Integer;
begin
  Dialog := CreateMessageDialog(Text, DlgType, Buttons);
  Shown := TList.Create;
  try
    if Length(Captions) > 0 then
      begin
        // The dialog makes its buttons in the order of TMsgDlgBtn
        for i := 0 to Dialog.ComponentCount - 1 do
          if Dialog.Components[i] is TButton then
            begin
              Button := TButton(Dialog.Components[i]);
              if Shown.Count <= High(Captions) then
                begin
                  Button.Caption := Captions[Shown.Count];
                  Button.Width := Max(Button.Width, Dialog.Canvas.TextWidth(StripHotkey(Button.Caption)) + 24);
                end;
              if Button.ModalResult = mrNone then
                begin
                  Button.Hint := Link;
                  Button.OnClick := TBoxLink.Click;
                end;
              Shown.Add(Button);
            end;
        // The buttons side by side again, centred, the dialog wider when they need it
        Total := -Gap;
        for i := 0 to Shown.Count - 1 do
          Inc(Total, TButton(Shown[i]).Width + Gap);
        Dialog.ClientWidth := Max(Dialog.ClientWidth, Total + 2 * 16);
        X := (Dialog.ClientWidth - Total) div 2;
        for i := 0 to Shown.Count - 1 do
          begin
            TButton(Shown[i]).Left := X;
            Inc(X, TButton(Shown[i]).Width + Gap);
          end;
        if Default < Shown.Count then Dialog.ActiveControl := Shown[Default];
      end;
    Result := ShowOver(Dialog);
  finally
    Shown.Free;
    Dialog.Free;
  end;
end;

function AskNewName(const Name: string; out NewName: string): boolean;
var
  Value: string;
begin
  Value := Name;
  Result := LfsInputText('Rename ' + Name, Value);
  NewName := Trim(Value);
  Result := Result and (NewName <> '') and (NewName <> Name);
end;

function SetRow(List: TListView; Index: Integer; const Cells: array of string): TListItem;
var
  i: Integer;
begin
  if Index < List.Items.Count then Result := List.Items[Index] else Result := List.Items.Add;
  if Result.Caption <> Cells[0] then Result.Caption := Cells[0];
  for i := 0 to High(Cells) - 1 do
    begin
      if i = Result.SubItems.Count then Result.SubItems.Add('');
      if Result.SubItems[i] <> Cells[i + 1] then Result.SubItems[i] := Cells[i + 1];
    end;
end;

procedure CutRows(List: TListView; Count: Integer);
begin
  while List.Items.Count > Count do List.Items.Delete(List.Items.Count - 1);
end;

function RenameValue(Values: TStrings; const Name, NewName: string): boolean;
var
  Problem: string;
  i: Integer;
begin
  Problem := '';
  // A set: action, a list of actions and a placeholder end at these
  for i := 1 to Length(NewName) do
    if LfsCharIn(NewName[i], ['=', ';', '{', '}']) then Problem := 'A value''s name has no = ; { or } in it.';
  if not SameText(NewName, Name) and (Values.IndexOfName(NewName) >= 0) then
    Problem := Format('There is a value %s already.', [NewName]);
  Result := Problem = '';
  i := Values.IndexOfName(Name);
  if not Result then Ask(Problem, mtWarning, [mbOK])
  else if i >= 0 then Values[i] := NewName + '=' + Values.ValueFromIndex[i];
end;

end.
