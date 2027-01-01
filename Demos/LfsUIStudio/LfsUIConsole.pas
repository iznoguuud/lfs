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

unit LfsUIConsole;

// What LfsUI Runner Console writes. No window of the VCL in it.

interface

uses
  Windows, SysUtils, Classes, LfsTypes;

// A line of the output. In a console in UTF-16 (WriteConsoleW shows it whatever the console's code page is), in
// the colour of its Kind, LFS's own (lkMessage) in LFS's colours; redirected to a file or pipe in UTF-8 without any, written at once (nothing buffered: a test reads the
// file while the program runs)
procedure WriteLine(const Text: WideString = ''; Kind: TLfsLogKind = lkPlain);
// The command line asks for the help: /?, -h, --help
function AsksHelp: boolean;

var
  // Before and after a line is written to the console: what the user types there makes room for it
  OnBeforeLine, OnAfterLine: TThreadMethod;

implementation

procedure WriteLine(const Text: WideString; Kind: TLfsLogKind);
const
  EndOfLine: WideString = #13#10;
  // 0: the console's own
  KindColors: array[TLfsLogKind] of Word = (0, FOREGROUND_RED, FOREGROUND_GREEN, 0);
  // ^0 .. ^7, bright: black, which is none on a console's black, becomes dark grey
  TextColors: array[0..7] of Word = (FOREGROUND_INTENSITY, FOREGROUND_RED, FOREGROUND_GREEN, FOREGROUND_RED or
    FOREGROUND_GREEN, FOREGROUND_BLUE, FOREGROUND_RED or FOREGROUND_BLUE, FOREGROUND_GREEN or FOREGROUND_BLUE,
    FOREGROUND_RED or FOREGROUND_GREEN or FOREGROUND_BLUE);
var
  Output: THandle;
  Mode, Written: DWORD;
  Info: TConsoleScreenBufferInfo;
  Runs: TLfsTextRuns;
  Color: Word;
  Bytes: UTF8String;
  i: Integer;
begin
  Output := GetStdHandle(STD_OUTPUT_HANDLE);
  if GetConsoleMode(Output, Mode) then
    begin
      if Assigned(OnBeforeLine) then OnBeforeLine;
      Runs := LfsLogRuns(Text, Kind);
      if not GetConsoleScreenBufferInfo(Output, Info) then Info.wAttributes := 0;
      for i := 0 to High(Runs) do
        begin
          if Runs[i].Color < 0 then Color := KindColors[Kind] else Color := TextColors[Runs[i].Color];
          Color := Color or FOREGROUND_INTENSITY * Ord(Color <> 0);
          if Info.wAttributes = 0 then Color := 0;
          if Color <> 0 then SetConsoleTextAttribute(Output, (Info.wAttributes and $FFF0) or Color);
          WriteConsoleW(Output, PWideChar(Runs[i].Text), Length(Runs[i].Text), Written, nil);
          if Color <> 0 then SetConsoleTextAttribute(Output, Info.wAttributes);
        end;
      WriteConsoleW(Output, PWideChar(EndOfLine), Length(EndOfLine), Written, nil);
      if Assigned(OnAfterLine) then OnAfterLine;
    end
  else
    begin
      Bytes := UTF8Encode(LfsLogText(Text, Kind) + EndOfLine);
      WriteFile(Output, PAnsiChar(Bytes)^, Length(Bytes), Written, nil);
    end;
end;

function AsksHelp: boolean;
var
  i: Integer;
begin
  Result := true;
  for i := 1 to ParamCount do
    if (ParamStr(i) = '/?') or (ParamStr(i) = '-?') or SameText(ParamStr(i), '-h') or SameText(ParamStr(i), '/h') or
      SameText(ParamStr(i), '--help') or SameText(ParamStr(i), '/help') then exit;
  Result := false;
end;

end.