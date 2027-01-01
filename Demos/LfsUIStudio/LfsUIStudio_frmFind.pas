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

unit LfsUIStudio_frmFind;

// Find (Ctrl+F) and Replace (Ctrl+H) in the editor shown, the script's or the test's: a text or a regular expression.
// All it finds is marked in the editor while the window is open, as it is typed, and which one of how many is selected
// is told (Found). Find next and Find previous (F3, Shift+F3) go on without the window. It is one window for both: Find
// has no place for the replacement.

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, LfsUIScriptEdit, LfsUIStudio_frmMain;

type
  TfrmFind = class(TfrmSide)
    lblFind: TLabel;
    cbFind: TComboBox;
    chkMatchCase: TCheckBox;
    chkWholeWord: TCheckBox;
    chkRegExp: TCheckBox;
    lblFound: TLabel;
    lblReplace: TLabel;
    cbReplace: TComboBox;
    btnNext: TButton;
    btnPrevious: TButton;
    btnClose: TButton;
    btnReplace: TButton;
    btnReplaceAll: TButton;
    procedure cbFindChange(Sender: TObject);
    procedure btnFindClick(Sender: TObject);
    procedure btnReplaceClick(Sender: TObject);
    procedure btnReplaceAllClick(Sender: TObject);
    procedure btnCloseClick(Sender: TObject);
    procedure FormHide(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
  private
    FEditor: TLfsUIScriptEdit;
    function Search: TLfsUISearch;
    procedure ShowFound(const Text: string = '');
    procedure SetEditor(Value: TLfsUIScriptEdit);
    procedure Keep(Box: TComboBox);
    function GetFound: string;
  public
    // Shown for the Editor, with its selected text when that is in one line
    procedure Open(WithReplace: boolean);
    // The next one, or the one before, selected in the Editor; false when there is none
    function Find(Down: boolean = true): boolean;
    // Hidden with the project; not shown again by itself
    procedure ProjectChanged(Open: boolean); override;
    // The one searched
    property Editor: TLfsUIScriptEdit read FEditor write SetEditor;
    // How the last search went: '3 of 17'
    property Found: string read GetFound;
  end;

var
  frmFind: TfrmFind;

implementation

uses
  LfsUI_Common;

{$R *.dfm}

const
  KeptTexts = 20; // in each list

// Destroyed before the main form, which still asks for it as it goes
procedure TfrmFind.FormDestroy(Sender: TObject);
begin
  frmFind := nil;
end;

procedure TfrmFind.SetEditor(Value: TLfsUIScriptEdit);
begin
  if Value = FEditor then exit;
  if Assigned(FEditor) then FEditor.ClearMatches;
  FEditor := Value;
  if Visible then cbFindChange(nil);
end;

procedure TfrmFind.ProjectChanged(Open: boolean);
begin
  if not Open then Hide;
end;

function TfrmFind.Search: TLfsUISearch;
begin
  Result.What := cbFind.Text;
  Result.MatchCase := chkMatchCase.Checked;
  Result.WholeWord := chkWholeWord.Checked;
  Result.RegExp := chkRegExp.Checked;
end;

function TfrmFind.GetFound: string;
begin
  Result := lblFound.Caption;
end;

procedure TfrmFind.Open(WithReplace: boolean);
const
  Captions: array[boolean] of string = ('Find', 'Replace');
var
  Selected: string;
  Last: TButton; // the lowest one
begin
  Caption := Captions[WithReplace];
  lblReplace.Visible := WithReplace;
  cbReplace.Visible := WithReplace;
  btnReplace.Visible := WithReplace;
  btnReplaceAll.Visible := WithReplace;
  if WithReplace then Last := btnReplaceAll else Last := btnClose;
  ClientHeight := Last.Top + Last.Height + btnNext.Top;
  Selected := FEditor.SelText;
  if (Selected <> '') and (Pos(#10, Selected) = 0) and (Pos(#13, Selected) = 0) then cbFind.Text := Selected;
  ShowInFront;
  cbFindChange(nil);
  cbFind.SetFocus;
  cbFind.SelectAll;
end;

// What is searched for changed: all of it is marked, nothing is gone to yet
procedure TfrmFind.cbFindChange(Sender: TObject);
begin
  // An expression says itself where a word ends
  chkWholeWord.Enabled := not chkRegExp.Checked;
  ShowFound;
end;

// All matches marked, and how many there are, or Text, told
procedure TfrmFind.ShowFound(const Text: string);
var
  Index, Count: Integer;
begin
  Count := FEditor.MarkMatches(Search);
  Index := FEditor.MatchIndex;
  if Text <> '' then lblFound.Caption := Text
  else if cbFind.Text = '' then lblFound.Caption := ''
  else if not FEditor.ValidSearch(Search) then lblFound.Caption := 'This is no regular expression'
  else if Count = 0 then lblFound.Caption := Format('"%s" was not found', [cbFind.Text])
  else if Index > 0 then lblFound.Caption := Format('%d of %d', [Index, Count])
  else lblFound.Caption := Format('%d found', [Count]);
end;

// The text of a box first in its list
procedure TfrmFind.Keep(Box: TComboBox);
var
  Text: string;
begin
  Text := Box.Text;
  if Text = '' then exit;
  PutFirst(Box.Items, Text, KeptTexts);
  // Its item deleted takes the text out of the box
  Box.Text := Text;
end;

function TfrmFind.Find(Down: boolean): boolean;
begin
  Keep(cbFind);
  Result := FEditor.FindText(Search, Down);
  ShowFound;
end;

procedure TfrmFind.btnFindClick(Sender: TObject);
begin
  if cbFind.Text <> '' then Find(Sender <> btnPrevious);
end;

// The one selected, when it is one, then on to the next
procedure TfrmFind.btnReplaceClick(Sender: TObject);
begin
  if cbFind.Text = '' then exit;
  Keep(cbReplace);
  FEditor.ReplaceFound(Search, cbReplace.Text);
  Find;
end;

procedure TfrmFind.btnReplaceAllClick(Sender: TObject);
begin
  if cbFind.Text = '' then exit;
  Keep(cbFind);
  Keep(cbReplace);
  ShowFound(Format('Replaced %d times', [FEditor.ReplaceAll(Search, cbReplace.Text)]));
end;

procedure TfrmFind.btnCloseClick(Sender: TObject);
begin
  Close;
end;

procedure TfrmFind.FormHide(Sender: TObject);
begin
  if Assigned(FEditor) then FEditor.ClearMatches;
end;

end.
