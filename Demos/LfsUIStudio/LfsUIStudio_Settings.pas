unit LfsUIStudio_Settings;

// The dialog of a project's settings (TLfsUISettings), of LfsUI Studio and of LfsUI Runner's window: a row for each,
// its title and a box to tick, a list or a field.
// OK takes them when each one fits, Defaults puts the script's own values back into the rows.

interface

uses
  Classes, Controls, Forms, StdCtrls, ExtCtrls, Dialogs, FlatLook_Ui, LfsUISettings, LfsDialogs, LfsUIStudio_Common;

type
  TSettingsDialog = class(TForm)
  private
    FSettings: TLfsUISettings;
    FEdits: array of TWinControl; // of FSettings' items: a TCheckBox, TComboBox or TEdit
    procedure MakeRows;
    function TextOf(Index: Integer): string;
    procedure Show(Index: Integer; const Value: string);
    procedure DefaultsClick(Sender: TObject);
    procedure TryClose(Sender: TObject; var CanClose: Boolean);
  end;

// Settings, loaded, those of the project Title, changed by the user and saved; false when they stay as they are, when
// there are none or they cannot be saved (told)
function EditSettings(const Title: string; Settings: TLfsUISettings): boolean;

implementation

uses
  SysUtils, Math;

const
  Margin = 8;
  RowHeight = 26;
  RowsShown = 16; // more are scrolled to
  EditWidth = 140;
  EditHeight = 21;
  TitleLeast = 220;
  TitleMost = 460;
  BarWidth = 20; // the scroll bar's
  ButtonsHeight = 41;

function EditSettings(const Title: string; Settings: TLfsUISettings): boolean;
var
  Form: TSettingsDialog;
  i: Integer;
begin
  Result := false;
  if Settings.Count = 0 then
    begin
      Ask(Title + ' has no settings', mtInformation, [mbOK]);
      exit;
    end;
  Form := TSettingsDialog(LfsNewDialog(TSettingsDialog, 'Settings of ' + Title, 0, 0));
  try
    Form.FSettings := Settings;
    Form.MakeRows;
    if Form.ShowModal <> mrOk then exit;
    for i := 0 to Settings.Count - 1 do
      Settings[i].Value := Form.TextOf(i);
    try
      Settings.Save;
      Result := true;
    except
      on E: Exception do Ask(E.Message, mtError, [mbOK]);
    end;
  finally
    Form.Free;
  end;
end;

{ TSettingsDialog }

procedure TSettingsDialog.MakeRows;
var
  Box: TScrollBox;
  Rows: TPanel;
  Row: TLabel;
  Defaults: TButton;
  Kind: TWinControlClass;
  Title: string;
  i, TitleWidth: Integer;
begin
  Canvas.Font := Font;
  TitleWidth := TitleLeast;
  for i := 0 to FSettings.Count - 1 do
    TitleWidth := Max(TitleWidth, Canvas.TextWidth(FSettings[i].Title + FSettings[i].Range) + 2 * Margin);
  TitleWidth := Min(TitleWidth, TitleMost);
  ClientWidth := TitleWidth + EditWidth + 3 * Margin + BarWidth;
  ClientHeight := Min(FSettings.Count, RowsShown) * RowHeight + 2 * Margin + ButtonsHeight;
  Box := TScrollBox(LfsAddControl(Self, TScrollBox, 0, 0, ClientWidth, ClientHeight - ButtonsHeight));
  Box.BorderStyle := bsNone;
  // Not in the box itself: labels beside edits stay unpainted there. An edit has its parent draw what is behind it, which
  // a scroll box leaves to Windows, and that takes the whole box as painted
  Rows := TPanel(LfsAddControl(Box, TPanel, 0, 0, TitleWidth + EditWidth + 3 * Margin,
    FSettings.Count * RowHeight + 2 * Margin));
  Rows.BevelOuter := bvNone;
  SetLength(FEdits, FSettings.Count);
  for i := 0 to FSettings.Count - 1 do
    begin
      if FSettings[i].Kind = stSwitch then Kind := TCheckBox
      else if FSettings[i].Choices.Count > 0 then Kind := TComboBox
      else Kind := TEdit;
      FEdits[i] := TWinControl(LfsAddControl(Rows, Kind, TitleWidth + 2 * Margin, Margin + i * RowHeight, EditWidth,
        EditHeight));
      if Kind = TComboBox then
        begin
          TComboBox(FEdits[i]).Style := csDropDownList;
          TComboBox(FEdits[i]).Items := FSettings[i].Choices;
        end;
      Title := FSettings[i].Title;
      if FSettings[i].Range <> '' then Title := Format('%s (%s)', [Title, FSettings[i].Range]);
      Row := TLabel(LfsAddControl(Rows, TLabel, Margin, Margin + i * RowHeight + 4, TitleWidth, 13));
      Row.AutoSize := false;
      Row.Width := TitleWidth;
      Row.Caption := Title;
      Row.ShowAccelChar := false;
      Row.FocusControl := FEdits[i];
      Show(i, FSettings[i].Value);
    end;
  Defaults := TButton(LfsAddControl(Self, TButton, Margin, ClientHeight - Margin - 25, 75, 25));
  Defaults.Caption := 'Defaults';
  Defaults.OnClick := DefaultsClick;
  LfsAddDialogButtons(Self, 'OK');
  if Length(FEdits) > 0 then ActiveControl := FEdits[0];
  OnCloseQuery := TryClose;
end;

procedure TSettingsDialog.Show(Index: Integer; const Value: string);
begin
  if FEdits[Index] is TCheckBox then
    TCheckBox(FEdits[Index]).Checked := Value = 'true'
  else if FEdits[Index] is TComboBox then
    TComboBox(FEdits[Index]).ItemIndex := TComboBox(FEdits[Index]).Items.IndexOf(Value)
  else
    TEdit(FEdits[Index]).Text := Value;
end;

function TSettingsDialog.TextOf(Index: Integer): string;
const
  Switches: array[boolean] of string = ('false', 'true');
begin
  if FEdits[Index] is TCheckBox then
    Result := Switches[TCheckBox(FEdits[Index]).Checked]
  else if FEdits[Index] is TComboBox then
    Result := TComboBox(FEdits[Index]).Text
  else
    Result := Trim(TEdit(FEdits[Index]).Text);
end;

procedure TSettingsDialog.DefaultsClick(Sender: TObject);
var
  i: Integer;
begin
  for i := 0 to FSettings.Count - 1 do
    Show(i, FSettings[i].Own);
end;

// OK only when every value fits: the first that does not is told and gets the focus
procedure TSettingsDialog.TryClose(Sender: TObject; var CanClose: Boolean);
var
  Wrong: string;
  i: Integer;
begin
  if ModalResult <> mrOk then exit;
  for i := 0 to FSettings.Count - 1 do
    begin
      Wrong := FSettings[i].Problem(TextOf(i));
      if Wrong = '' then continue;
      CanClose := false;
      Ask(FSettings[i].Title + ': ' + Wrong, mtError, [mbOK]);
      FEdits[i].SetFocus;
      exit;
    end;
end;

end.
