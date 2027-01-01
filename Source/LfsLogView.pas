{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsLogView;

{$INCLUDE .\LfsDefines.inc}

// TLfsLogView: a log's lines, the latest at the end, as the OnLog events of the components give them (TLfsLogEvent). Each is
// drawn in the colour of its kind: an error's red, a passed test's total green, LFS's own messages (lkMessage) in LFS's
// colours, all of them for a light ground or a dark one, as its Color is; without Colored in the Font's alone. A Font's
// colour that cannot be read on the ground gives way to one that can: another Color needs no other Font. It follows
// its end until it is scrolled away from it. A right click selects the line under the mouse, for the PopupMenu.

interface

uses
  Windows, Messages, Classes, Graphics, Controls, StdCtrls, LfsTypes;

const
  LfsLogGround = TColor($001E1E1E); // the Color of a new one, unless clWindow is dark

type
  TLfsLogView = class(TListBox)
  private
    FColored: boolean;
    FMaxLines: Integer;
    FEndTop: Integer; // the top line when last scrolled to the end, -1 once scrolled away from it
    procedure SetColored(const Value: boolean);
    function GetKind(Index: Integer): TLfsLogKind;
    function GetLineTag(Index: Integer): Word;
    function GetText(Index: Integer): string;
    procedure FitRows;
    procedure CMFontChanged(var Message: TMessage); message CM_FONTCHANGED;
    procedure CMColorChanged(var Message: TMessage); message CM_COLORCHANGED;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState); override;
    procedure DoContextPopup(MousePos: TPoint; var Handled: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    // A line at the end, scrolled to unless the log was scrolled away from there. Tag: a number of the program's
    procedure Add(const Line: string; Kind: TLfsLogKind = lkPlain; Tag: Word = 0);
    // The selected line on the clipboard, without colour codes
    procedure CopyLine;
    // Of a line: its kind, its Tag, and its text as it is read, without colour codes (Items has them)
    property Kinds[Index: Integer]: TLfsLogKind read GetKind;
    property LineTags[Index: Integer]: Word read GetLineTag;
    property Texts[Index: Integer]: string read GetText;
  published
    // The lines in the colours of their kinds, LFS's messages in LFS's; false: all in the Font's
    property Colored: boolean read FColored write SetColored default true;
    // Past so many lines the oldest tenth goes; 0: no limit
    property MaxLines: Integer read FMaxLines write FMaxLines default 5000;
    property Color default LfsLogGround;
    property ItemHeight stored false; // the Font's
    property ParentFont default false;
    property Style default lbOwnerDrawFixed;
  end;

implementation

uses
  Math, Clipbrd;

const
  // Text on a light ground, on a dark one, for a Font's colour less than LeastContrast from the ground (LfsBrightness)
  PlainColors: array[boolean] of TColor = (clWindowText, $00DCDCDC);
  LeastContrast = 40;

constructor TLfsLogView.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FColored := true;
  FMaxLines := 5000;
  Style := lbOwnerDrawFixed;
  // a dark window's own ground does for the colours too
  if LfsIsDark(clWindow) then Color := clWindow else Color := LfsLogGround;
  Font.Name := 'Consolas';
  Font.Height := -12;
  Font.Color := PlainColors[true];
end;

procedure TLfsLogView.SetColored(const Value: boolean);
begin
  if FColored = Value then exit;
  FColored := Value;
  Invalidate;
end;

// A line's object is its kind and its tag (Add)
function TLfsLogView.GetKind(Index: Integer): TLfsLogKind;
begin
  Result := TLfsLogKind(LoWord(Integer(Items.Objects[Index])));
end;

function TLfsLogView.GetLineTag(Index: Integer): Word;
begin
  Result := HiWord(Integer(Items.Objects[Index]));
end;

function TLfsLogView.GetText(Index: Integer): string;
begin
  Result := LfsFromWide(LfsLogText(LfsToWide(Items[Index]), Kinds[Index]));
end;

// The rows as high as the Font, with a pixel over the text and one under it. Its Canvas would need the window, which is
// not there yet when it is made
procedure TLfsLogView.FitRows;
begin
  ItemHeight := LfsFontHeight(Font) + 2;
end;

procedure TLfsLogView.CreateParams(var Params: TCreateParams);
begin
  FitRows;
  inherited CreateParams(Params);
end;

procedure TLfsLogView.CMFontChanged(var Message: TMessage);
begin
  inherited;
  FitRows;
end;

// The VCL paints an opaque control again without erasing it: the ground under the last row would keep the old colour
procedure TLfsLogView.CMColorChanged(var Message: TMessage);
begin
  inherited;
  if HandleAllocated then InvalidateRect(Handle, nil, true);
end;

// The ground is the brush's, as the VCL set it: Color, the selection's, or none when a program's look has drawn it
procedure TLfsLogView.DrawItem(Index: Integer; Rect: TRect; State: TOwnerDrawState);
const
  // clNone: the Font's; on a light ground, on a dark one
  KindColors: array[boolean, TLfsLogKind] of TColor = ((clNone, clRed, clGreen, clNone), (clNone, $6060FF, $60E060, clNone));
  // Of ^0 .. ^7 those that are hard to read there: black and blue on a dark ground; yellow, cyan, green and white on a light one
  TextColors: array[boolean, 0..7] of TColor = (($000000, $0000FF, $008000, $008080, $FF0000, $C000C0, $808000, $808080),
    ($808080, $4040FF, $00FF00, $00FFFF, $FF9050, $FF60FF, $FFFF00, $FFFFFF));
var
  Runs: TLfsTextRuns;
  Kind: TLfsLogKind;
  Dark, Selected: boolean;
  Plain, RunColor: TColor;
  i: Integer;
begin
  if Assigned(OnDrawItem) then
    begin
      inherited DrawItem(Index, Rect, State);
      exit;
    end;
  Kind := Kinds[Index];
  Runs := LfsLogRuns(LfsToWide(Items[Index]), Kind);
  Dark := LfsIsDark(Color);
  Selected := odSelected in State;
  Canvas.FillRect(Rect);
  Canvas.Brush.Style := bsClear;
  Plain := Canvas.Font.Color; // the Font's, or the selection's
  if not Selected and (Abs(LfsBrightness(Plain) - LfsBrightness(Color)) < LeastContrast) then Plain := PlainColors[Dark];
  Canvas.MoveTo(Rect.Left + 2, Rect.Top + 1);
  for i := 0 to High(Runs) do
    begin
      RunColor := clNone;
      if FColored and not Selected then
        if Runs[i].Color < 0 then RunColor := KindColors[Dark, Kind] else RunColor := TextColors[Dark, Runs[i].Color];
      if RunColor = clNone then RunColor := Plain;
      Canvas.Font.Color := RunColor;
      // It leaves the pen behind the text
      Canvas.TextOut(Canvas.PenPos.X, Canvas.PenPos.Y, LfsFromWide(Runs[i].Text));
    end;
end;

// A right click selects no line by itself: the one under the mouse is, none below the last. From the keyboard (no place)
// the selected one stays
procedure TLfsLogView.DoContextPopup(MousePos: TPoint; var Handled: Boolean);
begin
  if MousePos.X >= 0 then ItemIndex := ItemAtPos(MousePos, true);
  inherited DoContextPopup(MousePos, Handled);
end;

// It follows its end while some of its last line is in view, or while its top line is where the last scroll to the end
// left it: a list made lower keeps its top line, which hides the last ones without anyone having scrolled
procedure TLfsLogView.Add(const Line: string; Kind: TLfsLogKind; Tag: Word);
var
  Top, Dropped, i: Integer;
  Follow: boolean;
begin
  Top := TopIndex;
  Follow := (Items.Count = 0) or (Top = FEndTop) or (ItemRect(Items.Count - 1).Top < ClientHeight);
  Items.AddObject(Line, TObject(MakeLong(Ord(Kind), Tag)));
  if (FMaxLines > 0) and (Items.Count > FMaxLines) then
    begin
      // Many at once: each time the whole list is painted again
      Dropped := Max(FMaxLines div 10, 1);
      Items.BeginUpdate;
      try
        for i := 1 to Dropped do
          Items.Delete(0);
        // The same lines stay in view
        TopIndex := Max(Top - Dropped, 0);
      finally
        Items.EndUpdate;
      end;
    end;
  if Follow then
    begin
      TopIndex := Items.Count - 1;
      FEndTop := TopIndex;
    end
  else
    FEndTop := -1;
end;

procedure TLfsLogView.CopyLine;
begin
  if ItemIndex >= 0 then Clipboard.AsText := Texts[ItemIndex];
end;

end.
