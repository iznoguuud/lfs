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
unit LfsUIRunnerCon_Entry;

// A line typed in LfsUI Runner Console, below its log: the log's lines go above it (WriteLine's hook). / and ! begin one,
// T an empty one for the chat, as in LFS. Enter gives it, Esc leaves it, Up and Down bring those typed before.

interface

uses
  Windows, SysUtils, Classes, LfsTypes;

type
  TConsoleEntry = class
  private
    FOpen: boolean;
    FText: WideString;
    FTyped: TStringList; // the last one at the end
    FAt: Integer; // the one of FTyped shown, their number for none
    procedure Take(const Text: WideString);
    procedure Recall(Step: Integer);
    function Line: WideString;
  public
    constructor Create;
    destructor Destroy; override;
    // A key pressed; false when it is none of the line's. Given: the line, once it is typed
    function Key(const Event: TKeyEventRecord; out Given: WideString): boolean;
    // The line taken from the console and written again
    procedure Hide;
    procedure Show;
  end;

implementation

const
  Prompt = '> ';
  MostKept = 50;

constructor TConsoleEntry.Create;
begin
  inherited;
  FTyped := TStringList.Create;
end;

destructor TConsoleEntry.Destroy;
begin
  FTyped.Free;
  inherited;
end;

// The width of a line of the console, 0 when the log goes elsewhere
function ConsoleWidth: Integer;
var
  Info: TConsoleScreenBufferInfo;
begin
  if GetConsoleScreenBufferInfo(GetStdHandle(STD_OUTPUT_HANDLE), Info) then Result := Info.dwSize.X else Result := 0;
end;

procedure WriteConsoleText(const Text: WideString);
var
  Written: DWORD;
begin
  WriteConsoleW(GetStdHandle(STD_OUTPUT_HANDLE), PWideChar(Text), Length(Text), Written, nil);
end;

// Its end, as much as fits: a line that wraps could not be taken away again
function TConsoleEntry.Line: WideString;
begin
  Result := Prompt + FText;
  if Length(Result) >= ConsoleWidth then Result := Copy(Result, Length(Result) - ConsoleWidth + 2, MaxInt);
end;

procedure TConsoleEntry.Hide;
begin
  if FOpen and (ConsoleWidth > 0) then
    WriteConsoleText(#13 + WideString(StringOfChar(' ', ConsoleWidth - 1)) + #13);
end;

procedure TConsoleEntry.Show;
begin
  if FOpen and (ConsoleWidth > 0) then WriteConsoleText(Line);
end;

procedure TConsoleEntry.Take(const Text: WideString);
begin
  Hide;
  FText := Text;
  Show;
end;

procedure TConsoleEntry.Recall(Step: Integer);
begin
  if (FAt + Step < 0) or (FAt + Step > FTyped.Count) then exit;
  Inc(FAt, Step);
  if FAt = FTyped.Count then Take('') else Take(LfsToWide(FTyped[FAt]));
end;

function TConsoleEntry.Key(const Event: TKeyEventRecord; out Given: WideString): boolean;
const
  Ctrl = LEFT_CTRL_PRESSED or RIGHT_CTRL_PRESSED;
var
  Typed: WideChar;
begin
  Given := '';
  Typed := Event.UnicodeChar;
  Result := FOpen or (Typed = '/') or (Typed = '!') or
    (Event.wVirtualKeyCode = Ord('T')) and (Event.dwControlKeyState and Ctrl = 0);
  if not Result then exit;
  if not FOpen then
    begin
      FOpen := true;
      FText := '';
      FAt := FTyped.Count;
      if (Typed = '/') or (Typed = '!') then FText := Typed;
      Show;
      exit;
    end;
  case Event.wVirtualKeyCode of
    VK_ESCAPE, VK_RETURN:
      begin
        Hide;
        FOpen := false;
        if (Event.wVirtualKeyCode = VK_ESCAPE) or (Trim(FText) = '') then exit;
        Given := FText;
        FTyped.Add(LfsFromWide(FText));
        if FTyped.Count > MostKept then FTyped.Delete(0);
      end;
    VK_BACK: Take(Copy(FText, 1, Length(FText) - 1));
    VK_UP: Recall(-1);
    VK_DOWN: Recall(1);
  else
    if Typed >= ' ' then Take(FText + Typed);
  end;
end;

end.
