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

unit LfsUIStudio_frmValues;

// The project's values: the placeholders' values in a run, saved with the project and the values
// a program starts with. Add the placeholders gives every {name} of the screens without a value a
// row ({user} and {player} are LFS's names). OK applies them, without the rows that have no name. Rename gives the row
// selected another name, for the caller to follow in what uses it.

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms, {$IFDEF UNICODE} UITypes, {$ENDIF}
  Dialogs, StdCtrls, Grids, ValEdit;

type
  TfrmValues = class(TForm)
    vleValues: TValueListEditor;
    btnCollect: TButton;
    btnRename: TButton;
    btnOK: TButton;
    btnCancel: TButton;
    procedure btnCollectClick(Sender: TObject);
    procedure btnRenameClick(Sender: TObject);
  private
    FPlaceholders: TStrings;
    FRenamed: TStrings;
  end;

// Values (name=value) edited, Placeholders the names the screens use: true when OK changed them,
// false when nothing was edited. Renamed: 'old=new' for each one renamed, in their order
function EditValues(Values, Placeholders, Renamed: TStrings): boolean;

implementation

uses
  LfsUIProject, LfsUI_Common;

{$R *.dfm}

function EditValues(Values, Placeholders, Renamed: TStrings): boolean;
var
  Form: TfrmValues;
  i: Integer;
  Rows: TStrings;
  Left: TStringList;
begin
  Left := TStringList.Create;
  Form := TfrmValues.Create(Application);
  try
    Form.FPlaceholders := Placeholders;
    Form.FRenamed := Renamed;
    Form.vleValues.Strings.Assign(Values);
    Result := Form.ShowModal = mrOk;
    if not Result then exit;
    Rows := Form.vleValues.Strings;
    for i := 0 to Rows.Count - 1 do
      if Trim(Rows.Names[i]) <> '' then Left.Add(Rows[i]);
    Result := Left.Text <> Values.Text;
    if Result then Values.Assign(Left);
  finally
    Form.Free;
    Left.Free;
  end;
end;

procedure TfrmValues.btnCollectClick(Sender: TObject);
var
  i, Added: Integer;
  Name: string;
begin
  Added := 0;
  for i := 0 to FPlaceholders.Count - 1 do
    begin
      Name := FPlaceholders[i];
      if (vleValues.Strings.IndexOfName(Name) < 0) and not SameText(Name, LfsUIUserPlaceholder) and
        not SameText(Name, LfsUIPlayerPlaceholder) and not SameText(Name, LfsUIUnitsPlaceholder) then
        begin
          vleValues.Strings.Add(Name + '=');
          Inc(Added);
        end;
    end;
  if Added = 0 then Ask('Every placeholder has a value.', mtInformation, [mbOK]);
end;

procedure TfrmValues.btnRenameClick(Sender: TObject);
var
  Name, NewName: string;
begin
  Name := vleValues.Keys[vleValues.Row];
  if (vleValues.Strings.IndexOfName(Name) >= 0) and AskNewName(Name, NewName) and
    RenameValue(vleValues.Strings, Name, NewName) then FRenamed.Add(Name + '=' + NewName);
end;

end.
