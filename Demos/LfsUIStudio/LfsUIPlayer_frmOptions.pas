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

unit LfsUIPlayer_frmOptions;

// Tools > Options of LfsUI Player: which rows the timeline has, one for each kind of moment. OK applies it; the main form
// keeps it.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, Dialogs, StdCtrls, ComCtrls, LfsGamePlayer, LfsTimeline;

type
  TfrmOptions = class(TForm)
    pgcOptions: TPageControl;
    tsTimeline: TTabSheet;
    lblRows: TLabel;
    lvRows: TListView;
    lblRowsNote: TLabel;
    btnOK: TButton;
    btnCancel: TButton;
  private
    procedure Load(Timeline: TLfsTimeline);
    procedure Apply(Timeline: TLfsTimeline);
  end;

// The options of Timeline and its player edited and, after OK, applied
procedure EditOptions(Timeline: TLfsTimeline);

implementation

uses
  LfsUI_Common;

{$R *.dfm}

procedure EditOptions(Timeline: TLfsTimeline);
begin
  with TfrmOptions.Create(Application) do
    try
      Load(Timeline);
      if ShowModal = mrOk then Apply(Timeline);
    finally
      Free;
    end;
end;

procedure TfrmOptions.Load(Timeline: TLfsTimeline);
var
  Kind: TLfsMomentKind;
begin
  for Kind := Low(Kind) to High(Kind) do
    SetRow(lvRows, Ord(Kind), [LfsMomentNames[Kind]]).Checked := Kind in Timeline.Rows;
end;

// Moments without a row could not be switched any more: they are not shown. Those of a new row are, or it would be empty
procedure TfrmOptions.Apply(Timeline: TLfsTimeline);
var
  Kind: TLfsMomentKind;
  Rows, Added: TLfsMomentKinds;
begin
  Rows := [];
  for Kind := Low(Kind) to High(Kind) do
    if lvRows.Items[Ord(Kind)].Checked then Include(Rows, Kind);
  Added := Rows - Timeline.Rows;
  Timeline.Rows := Rows;
  Timeline.Player.Kinds := (Timeline.Player.Kinds + Added) * Rows;
end;

end.
