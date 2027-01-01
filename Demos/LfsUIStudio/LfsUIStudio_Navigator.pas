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

unit LfsUIStudio_Navigator;

// The list on the tool bar over the studio's editors: the sections of the text shown ('// ---- Name', bold) and its
// functions, in their order, or (SortByName) the functions of each section by their names. The box has the one the caret is in; one chosen is gone to. A form's combo box is of this
// class when its unit names this one after StdCtrls.
// - The list is made anew a moment after the last change of the text (ListSoon), not while it is open.
// - Chosen by a click or Enter; closed otherwise (Esc) the caret stays. The focus goes back to the editor either way.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, StdCtrls, LfsTypes, LfsClock, LfsUIScriptEdit;

type
  TComboBox = class(StdCtrls.TComboBox)
  private
    FEditor: TLfsUIScriptEdit;
    FTimer: TLfsTimer;
    FSortByName: boolean;
    procedure SetEditor(const Value: TLfsUIScriptEdit);
    procedure SetSortByName(Value: boolean);
    function ItemLine(Index: Integer): Integer;
    procedure TimerDone(Sender: TObject);
    procedure CaretMoved(Sender: TObject);
    procedure ShowCaret;
    procedure CNCommand(var Message: TWMCommand); message CN_COMMAND;
    procedure WMClosed(var Message: TMessage); message WM_APP + 1;
  protected
    procedure DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState); override;
  public
    // What the Editor's text has now, or once it is not changed for a moment
    procedure ListNow;
    procedure ListSoon;
    // The one whose text is listed
    property Editor: TLfsUIScriptEdit read FEditor write SetEditor;
    property SortByName: boolean read FSortByName write SetSortByName;
  end;

implementation

const
  WM_CLOSED = WM_APP + 1; // to the list itself: WParam 1 an item was chosen, 0 none
  SectionStart = '// ---- ';
  ListDelay = 300; // ms after the last change
  Indent = 14; // of a function, pixels

procedure TComboBox.SetEditor(const Value: TLfsUIScriptEdit);
begin
  FEditor := Value;
  FEditor.OnCaretChange := CaretMoved;
  ListNow;
end;

procedure TComboBox.SetSortByName(Value: boolean);
begin
  FSortByName := Value;
  ListNow;
end;

// An item's Object: its line (1 based) and whether it is a section. Never -1, which is Windows' error
function ItemObject(Line: Integer; IsSection: boolean): TObject;
begin
  Result := TObject(Line * 2 + Ord(IsSection));
end;

function TComboBox.ItemLine(Index: Integer): Integer;
begin
  Result := Integer(Items.Objects[Index]) div 2;
end;

procedure TComboBox.ListSoon;
begin
  if FTimer = nil then FTimer := LfsNewTimer(Self, TimerDone, ListDelay);
  FTimer.Enabled := false;
  FTimer.Enabled := true;
end;

procedure TComboBox.TimerDone(Sender: TObject);
begin
  if DroppedDown then exit;
  FTimer.Enabled := false;
  ListNow;
end;

procedure TComboBox.ListNow;
var
  Lines, Functions, Section, Found: TStringList;
  i, Next: Integer;

  procedure EndSection;
  begin
    if FSortByName then Section.Sort;
    Found.AddStrings(Section);
    Section.Clear;
  end;

begin
  if FEditor = nil then exit;
  Lines := TStringList.Create;
  Functions := TStringList.Create;
  Section := TStringList.Create;
  Found := TStringList.Create;
  try
    Lines.Text := FEditor.Text;
    FEditor.GetDeclarations(Functions, true);
    Next := 0;
    for i := 0 to Lines.Count - 1 do
      begin
        if Copy(Lines[i], 1, Length(SectionStart)) = SectionStart then
          begin
            EndSection;
            Found.AddObject(Trim(Copy(Lines[i], Length(SectionStart) + 1, MaxInt)), ItemObject(i + 1, true));
          end;
        while (Next < Functions.Count) and (Integer(Functions.Objects[Next]) <= i + 1) do
          begin
            Section.AddObject(Functions[Next], ItemObject(Integer(Functions.Objects[Next]), false));
            Inc(Next);
          end;
      end;
    EndSection;
    // Mostly only the lines are others: the box does not blink then
    if Found.Equals(Items) then
      for i := 0 to Found.Count - 1 do
        Items.Objects[i] := Found.Objects[i]
    else
      Items.Assign(Found);
  finally
    Found.Free;
    Section.Free;
    Functions.Free;
    Lines.Free;
  end;
  ShowCaret;
end;

// The nearest one that begins at the caret's line or above it
procedure TComboBox.ShowCaret;
var
  i, Line, Nearest: Integer;
begin
  if (FEditor = nil) or DroppedDown then exit;
  Line := FEditor.CaretLine;
  Nearest := -1;
  for i := 0 to Items.Count - 1 do
    if (ItemLine(i) <= Line) and ((Nearest < 0) or (ItemLine(i) > ItemLine(Nearest))) then Nearest := i;
  if ItemIndex <> Nearest then ItemIndex := Nearest;
end;

procedure TComboBox.CaretMoved(Sender: TObject);
begin
  if Sender = FEditor then ShowCaret;
end;

// Windows tells of a choice before the list is closed and the item set: it is gone to after that
procedure TComboBox.CNCommand(var Message: TWMCommand);
begin
  inherited;
  case Message.NotifyCode of
    CBN_SELENDOK: PostMessage(Handle, WM_CLOSED, 1, 0);
    CBN_SELENDCANCEL: PostMessage(Handle, WM_CLOSED, 0, 0);
  end;
end;

procedure TComboBox.WMClosed(var Message: TMessage);
begin
  if FEditor = nil then exit;
  if (Message.WParam = 1) and (ItemIndex >= 0) then
    FEditor.GotoLine(ItemLine(ItemIndex), true)
  // Closed as something else took the focus: it keeps it. The VCL's Focused is false for a list without an edit box
  else if GetFocus <> Handle then
    begin
      ShowCaret;
      exit;
    end;
  ShowCaret;
  if FEditor.CanFocus then FEditor.SetFocus;
end;

procedure TComboBox.DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState);
begin
  Canvas.FillRect(Rect);
  if (Index < 0) or (Index >= Items.Count) then exit;
  Inc(Rect.Left, 2);
  if Odd(Integer(Items.Objects[Index])) then
    Canvas.Font.Style := [fsBold]
  else if not (odComboBoxEdit in State) then
    Inc(Rect.Left, Indent);
  LfsDrawRowText(Canvas, Items[Index], Rect);
end;

end.
