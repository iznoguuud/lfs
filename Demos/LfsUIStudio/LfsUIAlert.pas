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

unit LfsUIAlert;

// Tells the owner of a server what failed, at an address on the web: a webhook of Discord's, or one that takes a plain
// text, as https://ntfy.sh/<name> does. LfsUI Runner and its console send the errors of a run there (AlertAddress of
// server.ini), the window of the servers tries an address. The first line goes out some seconds after it came, with those
// that came with it, then at most one message a minute. A text that was told is not told again for an hour. Lines stay
// while the address cannot be reached; what it refuses is dropped, as it would refuse it again.

interface

uses
  SysUtils, Classes, StrUtils, Math, LfsTypes, LfsClock, LfsJs, LfsWeb;

const
  LfsUIAlertLines = 10; // of a message, the others are counted
  LfsUIAlertFirst = 5000; // ms
  LfsUIAlertPause = 60000;
  LfsUIAlertAgain = 3600000; // until a text is told again

type
  TLfsUIAlerts = class
  private
    FWeb: TLfsWeb;
    FTimer: TLfsTimer;
    FAddress, FFrom, FProblem: string;
    FLines: TStringList; // that wait, those on their way first
    FTold: TLfsRepeats; // texts
    FLeftOut: Integer; // that wait without a place in FLines
    FSent, FSentLeftOut: Integer; // of these on their way
    FSending: boolean;
    FLast: Double; // LfsClockTicks of the last message
    FOnAnswer: TNotifyEvent;
    procedure SetAddress(const Value: string);
    procedure TimerRang(Sender: TObject);
    procedure WebAnswer(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
    procedure Wait;
  protected
    // A message on its way; Answered comes later
    procedure Post(const Text: string); virtual;
    // Status as of a TLfsWebAnswer
    procedure Answered(Status: Integer; const Text: string);
  public
    constructor Create;
    destructor Destroy; override;
    // One more line; nothing without an Address
    procedure Tell(const Text: string);
    // What waits goes now, not at its time
    procedure Flush;
    // All texts may be told again: what failed is over
    procedure Forget;
    // Another one drops what waits for the one before
    property Address: string read FAddress write SetAddress;
    // The first line of each message
    property From: string read FFrom write FFrom;
    // After each message: why it was not taken, '' for one that was
    property Problem: string read FProblem;
    property OnAnswer: TNotifyEvent read FOnAnswer write FOnAnswer;
  end;

// What is wrong with an Address, '' for one that can be asked, and for none
function LfsUIAlertProblem(const Address: string): string;
// A text as the address wants it, and what tells that it is so (a header)
function LfsUIAlertBody(const Address, Text: string; out Header: string): TLfsUtf8;

implementation

const
  LongestLine = 170; // Discord takes 2000 characters

function LfsUIAlertProblem(const Address: string): string;
begin
  Result := '';
  if (Address <> '') and (LfsWebHost(LfsToWide(Address)) = '') then Result := 'The address has to begin with https://.';
end;

// Discord: nobody is called by a name in the text (@everyone)
function LfsUIAlertBody(const Address, Text: string; out Header: string): TLfsUtf8;
var
  Host: string;
begin
  Host := '.' + LfsWebHost(LfsToWide(Address));
  if AnsiEndsText('.discord.com', Host) or AnsiEndsText('.discordapp.com', Host) then
    begin
      Header := 'Content-Type: application/json';
      Result := '{"content":' + LfsJsQuoted(Text) + ',"allowed_mentions":{"parse":[]}}';
    end
  else
    begin
      Header := 'Content-Type: text/plain; charset=utf-8';
      Result := LfsToUtf8(Text);
    end;
end;

{ TLfsUIAlerts }

constructor TLfsUIAlerts.Create;
begin
  inherited;
  FLines := TStringList.Create;
  FTold := TLfsRepeats.Create(LfsUIAlertAgain, true);
  FTimer := TLfsTimer.Create(nil);
  FTimer.OnTimer := TimerRang;
  FLast := -LfsUIAlertPause;
end;

destructor TLfsUIAlerts.Destroy;
begin
  FTimer.Free;
  FWeb.Free;
  FTold.Free;
  FLines.Free;
  inherited;
end;

procedure TLfsUIAlerts.Forget;
begin
  FTold.Clear;
end;

procedure TLfsUIAlerts.SetAddress(const Value: string);
begin
  if Value = FAddress then exit;
  FAddress := Value;
  FTimer.Enabled := false;
  if Assigned(FWeb) then FWeb.Forget;
  FSending := false;
  FSent := 0;
  FLines.Clear;
  FLeftOut := 0;
  FLast := -LfsUIAlertPause;
  Forget;
end;

procedure TLfsUIAlerts.Tell(const Text: string);
var
  Line: string;
begin
  if (FAddress = '') or FTold.Again(Text, LfsClockTicks) then exit;
  Line := FormatDateTime('hh:nn', LfsClockNow) + ' ' + Text;
  Line := LfsShortened(Line, LongestLine);
  if FLines.Count - FSent < LfsUIAlertLines then FLines.Add(Line) else Inc(FLeftOut);
  if not FSending and not FTimer.Enabled then Wait;
end;

// Until what waits may go
procedure TLfsUIAlerts.Wait;
begin
  FTimer.Enabled := false;
  FTimer.Interval := Round(EnsureRange(FLast + LfsUIAlertPause - LfsClockTicks, LfsUIAlertFirst, LfsUIAlertPause));
  FTimer.Enabled := true;
end;

procedure TLfsUIAlerts.TimerRang(Sender: TObject);
begin
  Flush;
end;

procedure TLfsUIAlerts.Flush;
var
  Text: string;
  i: Integer;
begin
  FTimer.Enabled := false;
  if FSending or (FLines.Count = 0) then exit;
  FSending := true;
  FLast := LfsClockTicks;
  FSent := FLines.Count;
  FSentLeftOut := FLeftOut;
  Text := FFrom;
  for i := 0 to FSent - 1 do Text := Text + #10 + FLines[i];
  if FSentLeftOut > 0 then Text := Text + #10 + Format('... and %d more', [FSentLeftOut]);
  try
    Post(Text);
  except
    on E: Exception do Answered(0, E.Message);
  end;
end;

procedure TLfsUIAlerts.Post(const Text: string);
var
  Body: TLfsUtf8;
  Header: string;
begin
  if FWeb = nil then
    begin
      FWeb := TLfsWeb.Create;
      FWeb.OnAnswer := WebAnswer;
    end;
  Body := LfsUIAlertBody(FAddress, Text, Header);
  FWeb.Send('', LfsToWide(FAddress), 'POST', LfsToWide(Header), Body);
end;

procedure TLfsUIAlerts.WebAnswer(Sender: TObject; const Name: string; Status: Integer; const Text: WideString);
begin
  Answered(Status, LfsFromWide(Text));
end;

procedure TLfsUIAlerts.Answered(Status: Integer; const Text: string);
var
  i: Integer;
begin
  if (Status >= 200) and (Status <= 299) then FProblem := ''
  else if Status = 0 then FProblem := Text
  else FProblem := Format('it answered with status %d', [Status]);
  FSending := false;
  // It can be another time: not reached, too often (429), a fault of its own
  if (Status <> 0) and (Status <> 429) and (Status < 500) then
    begin
      for i := 1 to FSent do FLines.Delete(0);
      Dec(FLeftOut, FSentLeftOut);
    end;
  FSent := 0;
  if FLines.Count > 0 then Wait;
  if Assigned(FOnAnswer) then FOnAnswer(Self);
end;

end.