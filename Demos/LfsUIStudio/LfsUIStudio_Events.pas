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

unit LfsUIStudio_Events;

// Insert event: the events the script does not have, each with what it is for; one of them chosen.

interface

uses
  Classes;

// Names in a dialog, Help their texts as 'name=text': true with the one chosen in Name
function ChooseEvent(Names, Help: TStrings; out Name: string): boolean;

implementation

uses
  SysUtils, Controls, Forms, StdCtrls, LfsDialogs;

type
  TEventDialog = class(TForm)
  private
    FHelp: TStrings;
    FList: TListBox;
    FText: TLabel;
    procedure ListClick(Sender: TObject);
    procedure ListDblClick(Sender: TObject);
  end;

procedure TEventDialog.ListClick(Sender: TObject);
begin
  if FList.ItemIndex < 0 then exit;
  // The label wraps the text itself
  FText.Caption := StringReplace(FHelp.Values[FList.Items[FList.ItemIndex]], #10, ' ', [rfReplaceAll]);
end;

procedure TEventDialog.ListDblClick(Sender: TObject);
begin
  if FList.ItemIndex >= 0 then ModalResult := mrOk;
end;

function ChooseEvent(Names, Help: TStrings; out Name: string): boolean;
var
  Dialog: TEventDialog;
begin
  Dialog := TEventDialog(LfsNewDialog(TEventDialog, 'Insert event', 460, 330));
  try
    Dialog.FHelp := Help;
    Dialog.FList := TListBox(LfsAddControl(Dialog, TListBox, 8, 8, 160, 280));
    Dialog.FText := TLabel(LfsAddControl(Dialog, TLabel, 180, 10, 272, 270));
    Dialog.FText.AutoSize := false;
    Dialog.FText.WordWrap := true;
    Dialog.FText.ShowAccelChar := false;
    Dialog.FList.Items.Assign(Names);
    Dialog.FList.ItemIndex := 0;
    Dialog.FList.OnClick := Dialog.ListClick;
    Dialog.FList.OnDblClick := Dialog.ListDblClick;
    Dialog.ListClick(nil);
    LfsAddDialogButtons(Dialog, 'Insert');
    Dialog.ActiveControl := Dialog.FList;
    Result := (Dialog.ShowModal = mrOk) and (Dialog.FList.ItemIndex >= 0);
    if Result then Name := Dialog.FList.Items[Dialog.FList.ItemIndex];
  finally
    Dialog.Free;
  end;
end;

end.
