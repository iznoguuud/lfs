{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

program LfsUIAlertTest;

// Tests of what tells the owner of a server that something failed (LfsUIAlert), without the web, by a clock of its own:
// what is sent and when, what is not told twice, what waits while the address cannot be reached, and how each address
// wants a text. Prints PASS / FAIL per check; the exit code is the number of failures. LfsJs.dll is needed beside it.
// dcc32 -U..\Source;..\Demos\LfsUIStudio LfsUIAlertTest.dpr

{$APPTYPE CONSOLE}

uses
  Windows, SysUtils, Classes, LfsTypes, LfsClock, LfsJs, LfsUIAlert,
  LfsTestChecks in 'LfsTestChecks.pas';

type
  // Keeps the messages in the place of the web; Status is what that answers
  TAlerts = class(TLfsUIAlerts)
  protected
    procedure Post(const Text: string); override;
  public
    Sent: TStringList;
    Status: Integer; // -1: no answer yet
    Answers: Integer;
    procedure Count(Sender: TObject);
    procedure Answer;
  end;

var
  Alerts: TAlerts;

procedure TAlerts.Post(const Text: string);
begin
  Sent.Add(Text);
  if Status >= 0 then Answer;
end;

procedure TAlerts.Answer;
begin
  Answered(Status, 'it cannot be reached');
end;

procedure TAlerts.Count(Sender: TObject);
begin
  Inc(Answers);
end;

// Time goes by; what was sent meanwhile without the lines' times, a | before each message
function After(Seconds: Integer): string;
var
  Lines: TStringList;
  Stop: Double;
  i, k: Integer;
begin
  Stop := LfsClockTime + 1000 * Seconds;
  while LfsClockMove(Stop) do ;
  Result := '';
  Lines := TStringList.Create;
  try
    for i := 0 to Alerts.Sent.Count - 1 do
      begin
        Lines.Text := StringReplace(Alerts.Sent[i], #10, #13#10, [rfReplaceAll]);
        Result := Result + '|' + Lines[0];
        for k := 1 to Lines.Count - 1 do
          if Copy(Lines[k], 1, 3) = '...' then
            Result := Result + ',' + Lines[k]
          else
            Result := Result + ',' + Copy(Lines[k], 7, MaxInt);
      end;
  finally
    Lines.Free;
  end;
  Alerts.Sent.Clear;
end;

procedure CheckText(const Name, Text, Expected: string);
begin
  Check(Name, Text = Expected, Format('"%s", not "%s"', [Text, Expected]));
end;

procedure Start(Status: Integer = 200);
begin
  Alerts.Address := '';
  Alerts.Address := 'https://ntfy.sh/mine';
  Alerts.Status := Status;
  Alerts.Sent.Clear;
end;

procedure CheckTimes;
var
  i: Integer;
begin
  Alerts.Tell('nobody');
  CheckText('without an address nothing is sent', After(120), '');
  Start;
  Alerts.Tell('one');
  CheckText('the first one waits for others', After(4), '');
  Alerts.Tell('two');
  CheckText('and goes with them', After(2), '|Here,one,two');
  Alerts.Tell('three');
  CheckText('at most one message a minute', After(50), '');
  CheckText('then the next one', After(10), '|Here,three');
  CheckText('nothing more', After(300), '');
  Alerts.Tell('one');
  CheckText('a text is not told again', After(120), '');
  After(3600);
  Alerts.Tell('one');
  CheckText('but after an hour', After(10), '|Here,one');
  Alerts.Forget;
  Alerts.Tell('one');
  CheckText('or once it is over', After(60), '|Here,one');
  for i := 1 to 14 do
    Alerts.Tell('error ' + IntToStr(i));
  CheckText('of many the first ten, the others counted', After(60),
    '|Here,error 1,error 2,error 3,error 4,error 5,error 6,error 7,error 8,error 9,error 10,... and 4 more');
  CheckText('counted once', After(120), '');
  Alerts.Tell(StringOfChar('x', 500));
  Check('a long line is cut', Length(After(60)) < 190);
  Check('a text is cut at its length, one that fits is not', (LfsShortened('abcdef', 5) = 'abcde...') and
    (LfsShortened('abcdef', 6) = 'abcdef'));
  for i := 1 to 1000 do
    Alerts.Tell('number ' + IntToStr(i));
  CheckText('a thousand of them make one message', After(60), '|Here,number 1,number 2,number 3,number 4,number 5,' +
    'number 6,number 7,number 8,number 9,number 10,... and 990 more');
  Alerts.Tell('late');
  Alerts.Flush;
  CheckText('at once when asked to', After(0), '|Here,late');
  Alerts.Flush;
  CheckText('nothing to send', After(120), '');
end;

procedure CheckAnswers;
begin
  Start(0);
  Alerts.Answers := 0;
  Alerts.Tell('one');
  CheckText('not reached', After(6), '|Here,one');
  CheckText('why is told', Alerts.Problem, 'it cannot be reached');
  Alerts.Tell('two');
  CheckText('tried again a minute later, with what came since', After(60), '|Here,one,two');
  Alerts.Status := 503;
  CheckText('a fault of its own too', After(60), '|Here,one,two');
  CheckText('told', Alerts.Problem, 'it answered with status 503');
  Alerts.Status := 429;
  CheckText('asked too often', After(60), '|Here,one,two');
  Alerts.Status := 204;
  CheckText('until it is taken', After(60), '|Here,one,two');
  CheckText('no problem any more', Alerts.Problem, '');
  Check('each answer is told', Alerts.Answers = 5, IntToStr(Alerts.Answers));
  CheckText('and that was it', After(300), '');
  Alerts.Status := 404;
  Alerts.Tell('three');
  CheckText('refused', After(60), '|Here,three');
  CheckText('not tried again', After(600), '');
  CheckText('told too', Alerts.Problem, 'it answered with status 404');

  // On its way for some time
  Start(-1);
  Alerts.Tell('one');
  CheckText('sent', After(6), '|Here,one');
  Alerts.Tell('two');
  CheckText('the next one waits for the answer', After(200), '');
  Alerts.Status := 200;
  Alerts.Answer;
  CheckText('and goes without the first', After(6), '|Here,two');

  // Another address, for another server
  Start(0);
  Alerts.Tell('one');
  After(6);
  Alerts.Address := 'https://ntfy.sh/other';
  Alerts.Status := 200;
  CheckText('nothing of the one before', After(300), '');
  Alerts.Tell('one');
  CheckText('and it knows nothing yet', After(6), '|Here,one');
end;

procedure CheckAddresses;

  procedure CheckBody(const Name, Address, Text, Body, Kind: string);
  var
    Given: TLfsUtf8;
    Header: string;
  begin
    Given := LfsUIAlertBody(Address, Text, Header);
    Check(Name, (Given = LfsToUtf8(Body)) and (Pos(Kind, Header) > 0), Format('%s: %s', [Header, string(Given)]));
  end;

begin
  CheckText('https', LfsUIAlertProblem('https://ntfy.sh/mine'), '');
  CheckText('none', LfsUIAlertProblem(''), '');
  Check('http is not taken', LfsUIAlertProblem('http://ntfy.sh/mine') <> '');
  Check('nor any other text', LfsUIAlertProblem('ntfy.sh/mine') <> '');
  CheckBody('a plain text', 'https://ntfy.sh/mine', 'a "b"'#10'c', 'a "b"'#10'c', 'text/plain');
  CheckBody('Discord', 'https://discord.com/api/webhooks/1/a', 'a "b"\'#10'c',
    '{"content":"a \"b\"\\\u000Ac","allowed_mentions":{"parse":[]}}', 'application/json');
  CheckBody('its other names', 'https://ptb.discord.com/api/webhooks/1/a', 'x',
    '{"content":"x","allowed_mentions":{"parse":[]}}', 'json');
  CheckBody('a host that only ends so is none', 'https://notdiscord.com/a', 'x', 'x', 'text/plain');
end;

begin
  LfsClockSimulate(true);
  Alerts := TAlerts.Create;
  try
    Alerts.Sent := TStringList.Create;
    Alerts.From := 'Here';
    Alerts.OnAnswer := Alerts.Count;
    CheckTimes;
    CheckAnswers;
    CheckAddresses;
  finally
    Alerts.Sent.Free;
    Alerts.Free;
    LfsClockSimulate(false);
  end;
  Writeln(Format('%d failed', [Failures]));
  ExitCode := Failures;
end.
