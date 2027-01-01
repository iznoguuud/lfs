{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsUILint;

{$INCLUDE .\LfsDefines.inc}

// The static checks of a whole project, without a run: is its XML whole, are its IDs free, is there everything its
// buttons and texts name, do its script and its test compile. They are written in JavaScript, lintProject in LfsUILint.js,
// linked as the RCDATA of LfsUILint.res (LfsUILint.rc), and run in an engine of their own, made at the first check and
// kept for the program's life.

interface

uses
  SysUtils, Classes, Contnrs, Variants, LfsTypes, LfsJs, LfsUIScript;

type
  // What is wrong, and where to go for it: a line of the script or of the test, or a screen and its element
  TLfsUIFinding = class
    IsError: boolean; // else a warning
    Kind: string; // of the check: 'xml', 'about', 'ids', 'layout', 'references' or 'script'
    Text: string; // the place's name ahead: 'screen Main, element 3: ...'
    FileLine: Integer; // of the project's file, from 1 (0: not known)
    InCode, InTest: boolean; // in the script, or in the test
    Line: Integer; // of it, from 1 (0: not known)
    Screen: string; // '' for none
    Element: Integer; // its ID, -1 for none
  end;

// What is found in Source, a project's text (TLfsUIProject.AsXML, or its file's), added to Findings (TLfsUIFinding), errors
// first; an exception when the checks cannot run
procedure LfsUILintProject(const Source: WideString; Findings: TObjectList);
// What a project can say of itself (TLfsUIProject.About), as the constants of a script with settings (TLfsUISettings)
function LfsUIAboutFacts: string;

implementation

{$R LfsUILint.res}

const
  LintResource = 'LFSUILINT';
  TimeLimit = 20000; // ms
  What = 'The checks';
  // Each finding handed over by a call of the function finding (TLinter.Found)
  Glue =
    'function lintText(source, events) {'#10 +
    '  for (const { level, check, where, line, text, screen, element, code, codeLine } of lintProject(source, events.split("\n"))) {'#10 +
    '    finding(level === "error", check, `${where}: ${text}`, line, code ?? "", codeLine ?? 0, screen ?? "",'#10 +
    '      element >= 0 ? element : -1);'#10 +
    '  }'#10 +
    '}'#10;

type
  TLinter = class
    Engine: TLfsJs;
    Events: string; // the names of a script's events, a line each
    Findings: TObjectList;
    constructor Create;
    destructor Destroy; override;
    procedure Found(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant);
  end;

var
  Linter: TLinter; // made at the first check

constructor TLinter.Create;
var
  Names: TStringList;
begin
  inherited;
  Names := TStringList.Create;
  try
    LfsUIScriptEvents(Names);
    Events := StringReplace(Trim(Names.Text), #13#10, #10, [rfReplaceAll]);
  finally
    Names.Free;
  end;
  Engine := TLfsJs.Create(256 shl 20, TimeLimit);
  Engine.OnHost := Found;
  Engine.AddFunction('finding', 0, 8);
  Engine.Load(LfsResourceText(HInstance, LintResource), What);
  Engine.Load(Glue, What);
end;

destructor TLinter.Destroy;
begin
  Engine.Free;
  inherited;
end;

// The texts exactly as the project has them: they are no LFS text here
procedure TLinter.Found(Sender: TObject; Id: Integer; const Args: array of Variant; var Value: Variant);
var
  Finding: TLfsUIFinding;
  Code: string;
begin
  Finding := TLfsUIFinding.Create;
  Findings.Add(Finding);
  Finding.IsError := Args[0];
  Finding.Kind := LfsFromWide(Engine.HostText(1));
  Finding.Text := LfsFromWide(Engine.HostText(2));
  Finding.FileLine := Args[3];
  Code := LfsFromWide(Engine.HostText(4));
  Finding.InCode := Code <> '';
  Finding.InTest := Code = 'test';
  Finding.Line := Args[5];
  Finding.Screen := LfsFromWide(Engine.HostText(6));
  Finding.Element := Args[7];
end;

// A function of LfsUILint.js or Glue called
function LintCall(const Name: string; const Args: array of Variant): Variant;
begin
  if Linter = nil then Linter := TLinter.Create;
  Result := Linter.Engine.Invoke(Name, Args, What);
end;

procedure LfsUILintProject(const Source: WideString; Findings: TObjectList);
begin
  if Linter = nil then Linter := TLinter.Create;
  Linter.Findings := Findings;
  LintCall('lintText', [Source, Linter.Events]);
end;

function LfsUIAboutFacts: string;
begin
  Result := VarToStr(LintCall('aboutFacts', []));
end;

initialization

finalization
  Linter.Free;

end.
