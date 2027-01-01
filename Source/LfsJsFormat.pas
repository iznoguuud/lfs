{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsJsFormat;

{$INCLUDE .\LfsDefines.inc}

// JavaScript formatted by Prettier, with the options a caller gives (TLfsJsFormatOptions; LfsJsFormatDefaults are
// Prettier's own: 80 columns, 2 spaces, semicolons, double quotes, trailing commas, an arrow's parameters in
// parentheses, spaces inside braces, keys quoted only where needed) but for the line ends, kept as the text has them:
// Prettier itself (External\Js\prettier_src.7z: its standalone build and its babel
// and estree plugins, 3.10.3, MIT, linked as the RCDATA of LfsJsFormat.res) run in a TLfsJs
// engine of its own (LfsJs.dll), made at the first format and kept for the program's life: loading
// Prettier takes about 0.4 s, a format of a 650-line script about 0.3 s. Its format is asynchronous: the
// engine runs the promise jobs before a call returns, so the next call reads the result.

interface

uses
  SysUtils, Windows, LfsTypes, LfsJs;

type
  // Prettier's options of the same names
  TLfsJsFormatOptions = record
    PrintWidth: Integer; // the column lines are wrapped at
    TabWidth: Integer; // spaces per indent level (a tab's width with UseTabs)
    UseTabs: boolean; // indents as tabs
    Semi: boolean; // a semicolon after every statement, else only where one is needed
    SingleQuote: boolean; // strings in single quotes, else double
    TrailingComma: string; // 'all', 'es5' (none after a function's parameters) or 'none'
    BracketSpacing: boolean; // { a } rather than {a}
    ArrowParens: string; // 'always' ((x) => x) or 'avoid' (x => x)
    QuoteProps: string; // an object's keys quoted 'as-needed', 'consistent' (all when one must be) or 'preserve'
  end;

const
  LfsJsTrailingCommas: array[0..2] of string = ('all', 'es5', 'none');
  LfsJsArrowParens: array[0..1] of string = ('always', 'avoid');
  LfsJsQuoteProps: array[0..2] of string = ('as-needed', 'consistent', 'preserve');

// Prettier's defaults
function LfsJsFormatDefaults: TLfsJsFormatOptions;

// Source formatted; false with Error ('message (line N)') when it does not parse, or for an option Prettier refuses
function LfsFormatJs(const Source: string; const Options: TLfsJsFormatOptions; out Formatted, Error: string): boolean;

implementation

{$R LfsJsFormat.res}

const
  // Prettier's resources, in the order they run (the plugins need the standalone build's globals)
  PrettierResources: array[0..2] of string = ('PRETTIER_STANDALONE', 'PRETTIER_BABEL', 'PRETTIER_ESTREE');
  // The calls: a format started, its error ('' for none) and its text read after it ran
  FormatScript =
    'var lfsFormatted = "", lfsFormatError = "";'#10 +
    'function lfsFormatStart(source, printWidth, tabWidth, useTabs, semi, singleQuote, trailingComma,'#10 +
    '    bracketSpacing, arrowParens, quoteProps) {'#10 +
    '  lfsFormatted = ""; lfsFormatError = "";'#10 +
    '  prettier.format(source, { parser: "babel", endOfLine: "auto", printWidth: printWidth, tabWidth: tabWidth,'#10 +
    '      useTabs: useTabs, semi: semi, singleQuote: singleQuote, trailingComma: trailingComma,'#10 +
    '      bracketSpacing: bracketSpacing, arrowParens: arrowParens, quoteProps: quoteProps,'#10 +
    '      plugins: [prettierPlugins.babel, prettierPlugins.estree] })'#10 +
    '    .then(function (text) { lfsFormatted = text; }, function (e) {'#10 +
    '      var message = String(e && e.message || e).split("\n")[0].replace(/ \(\d+:\d+\)$/, "");'#10 +
    '      lfsFormatError = e && e.loc && e.loc.start ? message + " (line " + e.loc.start.line + ")" : message;'#10 +
    '    });'#10 +
    '}'#10 +
    'function lfsFormatErrorText() { return lfsFormatError; }'#10 +
    'function lfsFormattedText() { return lfsFormatted; }'#10;
  MemoryLimit = 256 shl 20;
  TimeLimit = 20000; // ms a call: loading Prettier, or a format

var
  Engine: TLfsJs;

// The engine with Prettier loaded (made once; nil kept while loading fails)
function FormatEngine(out Error: string): TLfsJs;
var
  E: TLfsJs;
  i: Integer;
begin
  Error := '';
  if Engine = nil then
    begin
      E := TLfsJs.Create(MemoryLimit, TimeLimit);
      try
        for i := Low(PrettierResources) to High(PrettierResources) do
          E.Load(LfsResourceText(HInstance, PrettierResources[i]), 'Prettier');
        E.Load(FormatScript, 'Prettier');
      except
        on X: Exception do
          begin
            E.Free;
            Error := X.Message;
            Result := nil;
            exit;
          end;
      end;
      Engine := E;
    end;
  Result := Engine;
end;

function LfsJsFormatDefaults: TLfsJsFormatOptions;
begin
  with Result do
    begin
      PrintWidth := 80;
      TabWidth := 2;
      UseTabs := false;
      Semi := true;
      SingleQuote := false;
      TrailingComma := LfsJsTrailingCommas[0];
      BracketSpacing := true;
      ArrowParens := LfsJsArrowParens[0];
      QuoteProps := LfsJsQuoteProps[0];
    end;
end;

function LfsFormatJs(const Source: string; const Options: TLfsJsFormatOptions; out Formatted, Error: string): boolean;
var
  E: TLfsJs;
  V: Variant;
begin
  Result := false;
  Formatted := '';
  E := FormatEngine(Error);
  if E = nil then exit;
  if not (E.Call('lfsFormatStart', [LfsToWide(Source), Options.PrintWidth, Options.TabWidth, Options.UseTabs,
    Options.Semi, Options.SingleQuote, Options.TrailingComma, Options.BracketSpacing, Options.ArrowParens,
    Options.QuoteProps], V) and E.Call('lfsFormatErrorText', [], V)) then
    begin
      Error := E.Error;
      exit;
    end;
  Error := LfsFromWide(E.CallText);
  if Error <> '' then exit;
  if not E.Call('lfsFormattedText', [], V) then
    begin
      Error := E.Error;
      exit;
    end;
  Formatted := LfsFromWide(E.CallText);
  Result := true;
end;

initialization

finalization
  FreeAndNil(Engine);

end.
