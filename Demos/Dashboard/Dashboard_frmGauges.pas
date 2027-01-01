{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit Dashboard_frmGauges;

{$INCLUDE ..\..\Source\LfsDefines.inc}

// Floating window of the Dashboard: the radar of the viewed car on the left, its OutGauge (gear,
// RPM, speed, brake, throttle) and OutSim (acceleration) values on the right. The main
// form's game receives both: it hands them to ShowOutGauge and ShowOutSim.

interface

uses
  Windows, Messages, SysUtils, Classes, Graphics, Controls, Forms, ExtCtrls, StdCtrls, Math,
  InSim, LfsTypes, LfsOutSim, LfsRace, LfsRadar, LfsControls;

type
  TfrmGauges = class(TForm)
    pnlRadar: TPanel;
    LfsRadar1: TLfsRadar;
    lblRadar: TLabel;
    pnlGauges: TPanel;
    Label1: TLabel;
    Label2: TLabel;
    Label3: TLabel;
    Label11: TLabel;
    Label10: TLabel;
    Label9: TLabel;
    Label4: TLabel;
    Label5: TLabel;
    Label13: TLabel;
    Label12: TLabel;
    Label6: TLabel;
    Label7: TLabel;
    Label15: TLabel;
    Label14: TLabel;
    Label16: TLabel;
    Label8: TLabel;
    Shape1: TShape;
    procedure FormCreate(Sender: TObject);
  private
    procedure DragMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
  public
    // The race whose viewed car the radar shows
    procedure Link(Race: TLfsRace);
    // The values of an OutGauge packet, of an OutSim packet; ResetValues: every value '-'
    procedure ShowOutGauge(const packet: OutGaugePack);
    procedure ShowOutSim(const Data: TLfsOutSimData);
    procedure ResetValues;
  end;

var
  frmGauges: TfrmGauges;

implementation

{$R *.dfm}

{ TfrmGauges }

type
  TControlAccess = class(TControl); // OnMouseDown of any control

// Owned by the window of the form that owns it, not by the application's hidden window as every
// other form: Windows keeps an owned window above its owner, so that form never covers it.
// No title bar (BorderStyle bsNone), a thin border instead.
procedure TfrmGauges.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := Params.Style or WS_BORDER;
  if Owner is TWinControl then
    Params.WndParent := TWinControl(Owner).Handle;
end;

// A press of the left button anywhere moves the window, as on a title bar
procedure TfrmGauges.DragMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then exit;
  ReleaseCapture;
  Perform(WM_SYSCOMMAND, SC_MOVE or HTCAPTION, 0);
end;

procedure TfrmGauges.FormCreate(Sender: TObject);
var
  i: Integer;
begin
  // Dragged anywhere, with the move cursor everywhere
  OnMouseDown := DragMouseDown;
  Cursor := crSizeAll;
  for i := 0 to ComponentCount - 1 do
    if Components[i] is TControl then
      begin
        TControlAccess(Components[i]).OnMouseDown := DragMouseDown;
        TControl(Components[i]).Cursor := crSizeAll;
      end;
  // Painted off screen as a whole: the values do not flicker as they change
  SetWindowLong(pnlGauges.Handle, GWL_EXSTYLE, GetWindowLong(pnlGauges.Handle, GWL_EXSTYLE) or WS_EX_COMPOSITED);
  ResetValues;
end;

procedure TfrmGauges.Link(Race: TLfsRace);
begin
  LfsRadar1.Race := Race;
end;

procedure TfrmGauges.ResetValues;
const
  na = '-'; // not available
begin
  Label1.Caption := na;
  Label2.Caption := na;
  Label3.Caption := na;
  Label4.Caption := na;
  Label5.Caption := na;
  Label6.Caption := na;
  Label7.Caption := na;
  Label8.Caption := na;
end;

procedure TfrmGauges.ShowOutGauge(const packet: OutGaugePack);
begin
  Label1.Caption := Format('%d', [packet.Gear - 1]); // LFS: 0 reverse, 1 neutral, 2 first; shown -1, 0, 1
  Label2.Caption := Format('%.0f', [packet.RPM]);
  Label3.Caption := Format('%.0f', [packet.Speed * 3.6]); // m/s to km/h
  Label4.Caption := Format('%.0f%%', [packet.Brake * 100]);
  Label5.Caption := Format('%.0f%%', [packet.Throttle * 100]);
end;

// Both OutSim packet formats: the acceleration is in the main block
procedure TfrmGauges.ShowOutSim(const Data: TLfsOutSimData);

  // Signed, 3 decimals; a value that rounds to zero is shown as +0.000
  function AccelText(Value: Single): string;
  begin
    Result := iif(RoundTo(Value, -3) >= 0, '+', '-') + Format('%.3f', [Abs(Value)]);
  end;

begin
  if (Data.Opts and OSO_MAIN) = 0 then exit;
  Label6.Caption := AccelText(Data.Main.Accel.X);
  Label7.Caption := AccelText(Data.Main.Accel.Y);
  Label8.Caption := AccelText(Data.Main.Accel.Z);
end;

end.
