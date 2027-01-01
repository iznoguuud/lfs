{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUIDemo_frmMain;

interface

uses
  Windows, Messages, SysUtils, Variants, Classes, Graphics, Controls, Forms,
  Dialogs, StdCtrls, ExtCtrls, ActnList, InSim, LfsGame, LfsSocket, LfsUI,
  ComCtrls, LfsOutSim;

type
  TForm1 = class(TForm)
    pnlHeader: TPanel;
    btnConnect: TButton;
    btnDisconnect: TButton;
    ActionList1: TActionList;
    actConnect: TAction;
    actDisconnect: TAction;
    btnPanel: TButton;
    btnLayout: TButton;
    btnClear: TButton;
    LfsGame1: TLfsGame;
    LfsUI1: TLfsUI;
    StatusBar1: TStatusBar;
    Bevel1: TBevel;
    Memo1: TListBox;
    procedure actConnectExecute(Sender: TObject);
    procedure actDisconnectExecute(Sender: TObject);
    procedure ActionList1Update(Action: TBasicAction; var Handled: Boolean);
    procedure btnPanelClick(Sender: TObject);
    procedure btnLayoutClick(Sender: TObject);
    procedure btnClearClick(Sender: TObject);
    procedure LfsUI1Click(Sender: TObject; UCID, ClickID, CFlags, ReqI: Byte);
    procedure LfsUI1Type(Sender: TObject; UCID, ClickID: Byte; const Text: string; ReqI: Byte);
    procedure LfsUI1Clear(Sender: TObject; UCID: Byte);
    procedure LfsUI1Request(Sender: TObject; UCID: Byte);
    procedure LfsUI1Event(Sender: TObject; ClickID, CFlags: Byte; Text: string);
    // Button handlers named by the XML layout (onclick, ontype): published
    procedure LayoutTyped(Sender: TLfsButton; UCID: Byte; const Text: string);
    procedure LayoutOkClick(Sender: TLfsButton; UCID, CFlags: Byte);
    procedure LayoutCloseClick(Sender: TLfsButton; UCID, CFlags: Byte);
    procedure LfsGame1Error(Sender: TObject; const ErrorMessage: String);
  private
    FClicks: Integer;
    procedure CounterClick(Sender: TLfsButton; UCID, CFlags: Byte);
    procedure NameTyped(Sender: TLfsButton; UCID: Byte; const Text: string);
    procedure CloseClick(Sender: TLfsButton; UCID, CFlags: Byte);
  public
    procedure Log(const Fmt: string; const Args: array of const);
  end;

var
  Form1: TForm1;

implementation

{$R *.dfm}

const
  // A local program (ISF_LOCAL): its buttons are on this computer's screen, UCID 0
  Screen = 0;

  // The panel, in the area LFS keeps free for buttons (X 0 - 110, Y 30 - 170)
  idBack = 0;
  idTitle = 1;
  idCounter = 2;
  idName = 3;
  idColors = 4; // 8 buttons, one per colour
  idAlign = 12; // left, center, right
  idClose = 15;
  // On every screen, the garage and options too
  idBanner = 20;

  // XML layout: half units (0 - 400), handlers by the names of published methods
  LayoutXml =
    '<layout>' +
    '<element id="100" left="230" top="80" width="160" height="80" dark="1"/>' +
    '<element id="101" left="236" top="84" width="148" height="16" color="title" text="{title}"/>' +
    '<element id="102" left="236" top="102" width="148" height="14" light="1" align="left" text="Shown at {time}"/>' +
    '<element id="103" left="236" top="118" width="148" height="14" dark="1" click="1" color="text"' +
    ' caption="A message for the log" typein="60" text="Click to type a message" ontype="LayoutTyped"/>' +
    '<element id="104" left="236" top="138" width="72" height="16" dark="1" click="1" color="ok"' +
    ' text="OK" onclick="LayoutOkClick"/>' +
    '<element id="105" left="312" top="138" width="72" height="16" dark="1" click="1" color="cancel"' +
    ' text="Close" onclick="LayoutCloseClick"/>' +
    '</layout>';
  idLayoutFirst = 100;
  idLayoutLast = 105;

procedure TForm1.actConnectExecute(Sender: TObject);
begin
  LfsGame1.Active := true;
end;

procedure TForm1.actDisconnectExecute(Sender: TObject);
begin
  LfsGame1.Active := false;
end;

procedure TForm1.ActionList1Update(Action: TBasicAction; var Handled: Boolean);
begin
  actConnect.Enabled := not LfsGame1.Active;
  actDisconnect.Enabled := LfsGame1.Active;
end;

procedure TForm1.Log(const Fmt: string; const Args: array of const);
begin
  Memo1.Items.Insert(0, Format(Fmt, Args));
end;

// Managed buttons: LfsUI1 keeps them, calls their own handlers and shows them again when
// SHIFT+B asks for them
procedure TForm1.btnPanelClick(Sender: TObject);
const
  AlignText: array[TLfsButtonAlign] of string = ('Center', 'Left', 'Right');
var
  Button: TLfsButton;
  c: TLfsButtonColor;
  a: TLfsButtonAlign;
begin
  LfsUI1.Add(Screen, idBack, 5, 40, 100, 54, ISB_DARK).Send;

  Button := LfsUI1.Add(Screen, idTitle, 7, 42, 96, 8, 0, 'LfsUI demo');
  Button.Color := bcTitle;
  Button.Send;

  FClicks := 0;
  Button := LfsUI1.Add(Screen, idCounter, 7, 51, 96, 7, ISB_LIGHT or ISB_CLICK, 'Click me (left, right, ctrl, shift)');
  Button.OnClick := CounterClick;
  Button.Send;

  // A type-in dialog with a caption, filled with the button's text
  Button := LfsUI1.Add(Screen, idName, 7, 59, 96, 7, ISB_DARK or ISB_CLICK, 'Your name');
  Button.Color := bcText;
  Button.Caption := 'Type your name';
  Button.MaxChars := 24;
  Button.InitText := true;
  Button.OnType := NameTyped;
  Button.Send;

  for c := Low(TLfsButtonColor) to High(TLfsButtonColor) do
    begin
      Button := LfsUI1.Add(Screen, idColors + Ord(c), 7 + Ord(c) * 12, 67, 12, 7, ISB_DARK, IntToStr(Ord(c)));
      Button.Color := c;
      Button.Send;
    end;

  for a := Low(TLfsButtonAlign) to High(TLfsButtonAlign) do
    begin
      Button := LfsUI1.Add(Screen, idAlign + Ord(a), 7 + Ord(a) * 32, 75, 32, 7, ISB_LIGHT, AlignText[a]);
      Button.Align := a;
      Button.Send;
    end;

  Button := LfsUI1.Add(Screen, idClose, 73, 85, 30, 7, ISB_DARK or ISB_CLICK, 'Close');
  Button.Color := bcCancel;
  Button.OnClick := CloseClick;
  Button.Send;

  Button := LfsUI1.Add(Screen, idBanner, 80, 0, 40, 5, ISB_DARK, '^3LfsUI demo ^7running');
  Button.AlwaysOn := true;
  Button.Send;

  Log('%d managed buttons', [LfsUI1.ButtonCount]);
end;

procedure TForm1.CounterClick(Sender: TLfsButton; UCID, CFlags: Byte);
begin
  Inc(FClicks);
  Sender.Text := Format('Clicked %d times (%s)', [FClicks, LfsClickFlagsText(CFlags)]);
  Sender.SendText;
end;

procedure TForm1.NameTyped(Sender: TLfsButton; UCID: Byte; const Text: string);
begin
  Sender.Text := Text;
  Sender.SendText;
  Log('Name: %s', [Text]);
end;

// Deletes the panel, this button with it
procedure TForm1.CloseClick(Sender: TLfsButton; UCID, CFlags: Byte);
begin
  LfsUI1.DeleteButtons(idBack, idClose, Screen);
end;

// XML layout, managed: its handlers are the published methods it names
procedure TForm1.btnLayoutClick(Sender: TObject);
begin
  LfsUI1.SendUI(LayoutXml, ['title', 'XML layout', 'time', TimeToStr(Time)], Screen, true);
end;

procedure TForm1.LayoutTyped(Sender: TLfsButton; UCID: Byte; const Text: string);
begin
  Log('Message: %s', [Text]);
end;

procedure TForm1.LayoutOkClick(Sender: TLfsButton; UCID, CFlags: Byte);
begin
  LfsUI1.SendText(102, 'OK at ' + TimeToStr(Time), Screen);
end;

procedure TForm1.LayoutCloseClick(Sender: TLfsButton; UCID, CFlags: Byte);
begin
  LfsUI1.DeleteButtons(idLayoutFirst, idLayoutLast, Screen);
end;

procedure TForm1.btnClearClick(Sender: TObject);
begin
  LfsUI1.ClearButtons(Screen);
  Log('%d managed buttons', [LfsUI1.ButtonCount]);
end;

// Every click and text, after the button's own handler
procedure TForm1.LfsUI1Click(Sender: TObject; UCID, ClickID, CFlags, ReqI: Byte);
begin
  Log('Click: button %d, connection %d, %s', [ClickID, UCID, LfsClickFlagsText(CFlags)]);
end;

procedure TForm1.LfsUI1Type(Sender: TObject; UCID, ClickID: Byte; const Text: string; ReqI: Byte);
begin
  Log('Text: button %d, connection %d, "%s"', [ClickID, UCID, Text]);
end;

procedure TForm1.LfsUI1Clear(Sender: TObject; UCID: Byte);
begin
  Log('SHIFT+B cleared the buttons', []);
end;

procedure TForm1.LfsUI1Request(Sender: TObject; UCID: Byte);
begin
  Log('SHIFT+B asked for the buttons: %d shown again', [LfsUI1.ButtonCount]);
end;

// Every click and text once more, as one event (no connection; CFlags 0 for a text)
procedure TForm1.LfsUI1Event(Sender: TObject; ClickID, CFlags: Byte; Text: string);
begin
  Log('Event: button %d, flags %d, text "%s"', [ClickID, CFlags, Text]);
end;

procedure TForm1.LfsGame1Error(Sender: TObject; const ErrorMessage: String);
begin
	Log(ErrorMessage, []);
end;

end.
